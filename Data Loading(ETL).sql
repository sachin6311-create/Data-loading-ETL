CREATE DATABASE ETL;
USE ETL;

CREATE TABLE orders_staging (
    order_id VARCHAR(10),
    customer_id VARCHAR(10),
    sales_amount VARCHAR(50),   -- Keep as VARCHAR (raw data)
    order_date VARCHAR(20)      -- Keep as VARCHAR (raw format)
);

INSERT INTO orders_staging VALUES
('O101','C001','4500','12-01-2024'),
('O102','C002',NULL,'15-01-2024'),
('O103','C003','3200','2024/01/18'),
('O101','C001','4500','12-01-2024'),
('O104','C004','Three Thousand','20-01-2024'),
('O105','C005','5100','25-01-2024');

# Q1. Data Understanding
-- Identify all data quality issues present in the dataset that can cause problems during data loading.

 -- Find duplicate in table => order_id 0101 is twice

-- Identifying Invalid Sales_Amount

SELECT * FROM orders_staging
where sales_amount NOT REGEXP '^[0-9]+$'
AND sales_amount IS NOT NULL;    -- order_id 0104 has invalid amount

-- Find Invalid date formats

SELECT * FROM orders_staging
WHERE order_date LIKE '%/%';

# Q2. Primary Key Validation
-- Assume order_id is the Primary Key.
-- a) Is the dataset violating the Primary Key rule?
-- b) Which record(s) cause this violation?

# ANS : A Primary Key must: Be Unique  / Be NOT NULL

-- In the dataset, Order_ID O101 appears twice, which violates the uniqueness constraint.

SELECT order_id , count(*)
FROM orders_staging
group by order_id
having count(*) > 1;


# Q3. Missing Value Analysis
-- Which column(s) contain missing values?

SELECT * FROM orders_staging
where sales_amount IS NULL;  -- ORDER_ID 0102 HAS NULL VALUE IN SALES_AMOUNT

-- a) List the affected records

SELECT * FROM orders_staging
where sales_amount IS NULL;

-- b) Explain why loading these records without handling missing values is risky
-- ANS :-
/* 1️ Incorrect Business Calculations
 2️ Aggregation Errors
 3️ Primary / NOT NULL Constraint Failure
 4️ Reporting & Dashboard Issues
 5️ Downstream Data Corruption
 6️ Data Integrity Issues

Loading records without handling missing values
 is risky because it can lead to incorrect revenue
 calculations, biased aggregations, ETL pipeline failures 
 due to NOT NULL constraints, and inaccurate reporting.
 Missing values should be either imputed, flagged, or removed
 during the transformation phase to maintain data integrity.
*/

# Q4. Data Type Validation
-- Identify records where Sales_Amount violates expected data type rules.

SELECT *
FROM orders_staging
WHERE sales_amount NOT REGEXP '^[0-9]+$'; 

-- a) Which record(s) will fail numeric validation?

# ANS :-  -- order_id 0104 violeates data type rules.

-- b) What would happen if this dataset is loaded into a SQL table with Sales_amount as DECIMAL?
-- ANS :-
/*
 If the dataset is loaded into a SQL table where Sales_Amount is defined as DECIMAL, 
 non-numeric values like “Three Thousand” will cause a data type conversion error in
 strict mode, stopping the load process. If strict mode is disabled, MySQL may convert
 invalid values to 0.00, leading to incorrect revenue calculations. NULL values may either 
 load successfully or cause failure depending on NOT NULL constraints. Therefore, data must
 be validated and cleaned before loading.

*/

# Q5. Date Format Consistency
-- The column has multiple formats.
-- a) List all date formats present in the dataset

SELECT order_date ,
CASE
    WHEN order_date LIKE '%-%' THEN 'DD-MM-YYYY'
    WHEN order_date LIKE '%/%' THEN 'YYYY/MM/DD'
         END AS detected_format
   FROM orders_staging ;
   
-- b) Why is this a problem during data loading?
-- ANS:- 
/*
Inconsistent date formats cause problems during data loading because SQL
databases require standardized date formats for proper conversion into DATE
 datatype. Mixed formats can lead to parsing errors, incorrect date interpretation,
 NULL insertions, and ETL pipeline failures. Therefore, dates must be standardized 
 during the transformation phase before loading into the final table.

*/

#  Q6. Load Readiness Decision
-- Based on the dataset condition:
-- a) Should this dataset be loaded directly into the database? (Yes/No) 
-- b) Justify your answer with at least three reasons

-- ANS :- 
/*
a) No, the dataset should not be loaded directly into the database.

b) The dataset contains duplicate primary keys, invalid numeric values,
 missing sales amounts, and inconsistent date formats. These issues can
 cause load failures, incorrect calculations, and data integrity problems.
 Therefore, the dataset must be cleaned and validated during the transformation 
 phase before loading into the final table.
*/

# Q7. Pre-Load Validation Checklist
-- List the exact pre-load validation checks you would perform on this dataset before loading.
-- ANS :-

# Before loading, I would validate:

-- 1. Primary key uniqueness and non-null values



# Missing data in critical fields -  Identify NULL values in critical columns:
# Sales_Amount / Order_Date /Customer_ID

SELECT *
FROM orders_staging
WHERE sales_amount IS NULL
   OR order_date IS NULL
   OR customer_id IS NULL;


# 2.Numeric data type validation :- Ensure Sales_Amount contains only numeric values

SELECT *
FROM orders_staging
WHERE sales_amount NOT REGEXP '^[0-9]+$'
AND sales_amount IS NOT NULL;


# 3. Date format consistency and conversion :- Detect inconsistent formats

SELECT *
FROM orders_staging
WHERE order_date NOT LIKE '__-__-____'
  AND order_date NOT LIKE '____/__/__';
  
  -- Date Conversion Validation :-  Ensure dates can be converted to standard DATE format

-- Test conversion:

SELECT STR_TO_DATE(order_date, '%d-%m-%Y')
FROM orders_staging;

# 4. Duplicate record detection

SELECT order_id, COUNT(*)
FROM orders_staging
GROUP BY order_id
HAVING COUNT(*) > 1;

# 5. Business rule compliance (e.g., sales > 0)
-- Sales_Amount should be greater than 0

SELECT *
FROM orders_staging
WHERE CAST(sales_amount AS UNSIGNED) <= 0;

# 6.Duplicate Record Check (Full Row)
-- Identify fully duplicated rows

SELECT *, COUNT(*)
FROM orders_staging
GROUP BY order_id, customer_id, sales_amount, order_date
HAVING COUNT(*) > 1;

# Q8. Cleaning Strategy - Describe the step-by-step cleaning actions required to make this dataset load-ready
-- ANS :-
/* 
Step 1: Load Data into Staging Table

Import raw data as-is

Keep all columns as VARCHAR

Do NOT apply constraints yet

 Purpose: Preserve original data for auditing.
*/

# Step 2: Remove Duplicate Records
-- Problem: Order_ID O101 appears twice

/*Action:
Identify duplicates

Keep only one valid record

Remove extra rows */

DELETE s1 FROM orders_staging s1
JOIN orders_staging s2
ON s1.order_id = s2.order_id
AND s1.rowid > s2.rowid;


/*Step 3: Validate & Clean Sales_Amount
Problems:
NULL values

Text value: “Three Thousand”

Actions:
Convert valid numeric strings to DECIMAL

Replace invalid text values with NULL

Decide strategy:

Impute

Flag

Remove record (based on business rule) */

UPDATE orders_staging
SET sales_amount = NULL
WHERE sales_amount NOT REGEXP '^[0-9]+$';

/* Step 4: Standardize Date Format
Problem:
Mixed formats:

DD-MM-YYYY

YYYY/MM/DD

Action:
Convert all dates into standard format: */

UPDATE orders_staging
SET order_date = 
CASE
    WHEN order_date LIKE '%/%'
        THEN DATE_FORMAT(STR_TO_DATE(order_date, '%Y/%m/%d'), '%Y-%m-%d')
    ELSE DATE_FORMAT(STR_TO_DATE(order_date, '%d-%m-%Y'), '%Y-%m-%d')
END;

/*  Step 5: Handle Missing Values
For NULL Sales_Amount:
Choose strategy:
Flag missing  
Impute value
Remove record */

/* Step 6: Validate Business Rules
✔ Sales_Amount > 0
✔ Order_Date not in future
✔ Customer_ID exists

🔹 Step 7: Convert Data Types

Before loading into final table:

Sales_Amount → DECIMAL

Order_Date → DATE 

 Step 8: Load into Final Production Table
Insert clean data into structured table with:

PRIMARY KEY

NOT NULL constraints

Proper data types


Raw File
   ↓
Staging Table
   ↓
Remove Duplicates
   ↓
Fix Data Types
   ↓
Handle Missing Values
   ↓
Standardize Dates
   ↓
Validate Business Rules
   ↓
Load into Final Table

*/ 

# Q9. Loading Strategy Selection
-- Assume this dataset represents daily sales data.
-- a) Should a Full Load or Incremental Load be used? 
-- b) Justify your choice

-- ANS :- 
/*
a) Incremental Load should be used.

b) Since the dataset represents daily sales data, new records
 are continuously added. Incremental loading processes only new
 or updated records, improving performance, reducing system load,
 and ensuring scalability. Full loading would be inefficient and 
 resource-intensive for growing transactional data.
*/

/* Q10. BI Impact Scenario
Assume this dataset was loaded without cleaning and connected to a BI dashboard.

a) What incorrect results might appear in Total Sales KPI?
b) Which records specifically would cause misleading insights?
c) Why would BI tools not detect these issues automatically?

ANS :- a) The Total Sales KPI may be inflated due to duplicate Order_ID (O101),
 underestimated due to NULL Sales_Amount (O102), and incorrect due to invalid 
 numeric value (“Three Thousand” in O104).

b) Records O101 (duplicate), O102 (missing sales), O104 (invalid numeric), and
 O103 (date inconsistency) would cause misleading insights.

c) BI tools do not automatically detect these issues because they rely on the
 underlying database for data validation. They treat NULL values and incorrect 
 conversions as normal data and do not enforce primary key or business rule checks.

*/




