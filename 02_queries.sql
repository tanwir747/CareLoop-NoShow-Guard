-- MySQL 8 schema (SQLiteOnline: omit CREATE DATABASE / USE)
CREATE DATABASE IF NOT EXISTS noshowguard;
USE noshowguard;

CREATE TABLE clinics (
 clinic_id VARCHAR(5) PRIMARY KEY,
 clinic_name VARCHAR(40) NOT NULL,
 city VARCHAR(20) NOT NULL,
 tier VARCHAR(10),
 latitude DECIMAL(8,4),
 longitude DECIMAL(8,4),
 temp_c DECIMAL(5,1)
);

CREATE TABLE appointments (
 appointment_id VARCHAR(8) PRIMARY KEY,
 patient_id VARCHAR(8) NOT NULL,
 clinic_id VARCHAR(5) NOT NULL,
 booked_on DATE,
 appt_date DATE,
 age INT,
 gender VARCHAR(1),
 distance_km DECIMAL(5,1),
 fee_inr INT,
 booking_channel VARCHAR(10),
 visit_type VARCHAR(12),
 reminder_sent VARCHAR(3),
 prior_no_shows INT,
 status VARCHAR(10),
 lead_days INT,
 no_show INT,
 FOREIGN KEY (clinic_id) REFERENCES clinics(clinic_id)
);

-- Then run load_data.sql, followed by the queries below.

-- CareLoop Clinics — Part 2 queries
-- Run after creating the tables in Q1(1).docx and executing load_data.sql.
-- MySQL: CREATE DATABASE noshowguard; USE noshowguard;
-- SQLiteOnline: skip those two lines.

-- Task 2.1 duplicate-key test: expected duplicate primary-key error.
-- INSERT INTO appointments SELECT * FROM appointments WHERE appointment_id = 'A0001' LIMIT 1;
-- Expected: Duplicate entry 'A0001' for key 'appointments.PRIMARY' (MySQL)
-- SQLite equivalent wording: UNIQUE constraint failed: appointments.appointment_id

SELECT COUNT(*) AS appointments, SUM(no_show) AS no_shows FROM appointments;
SELECT COUNT(*) AS clinics FROM clinics;

-- Task 2.2: clinics with at least 95 bookings
SELECT c.clinic_name, c.city, COUNT(*) AS appointments,
       SUM(a.no_show) AS no_shows,
       ROUND(100.0 * SUM(a.no_show) / COUNT(*), 1) AS no_show_pct
FROM appointments a JOIN clinics c ON a.clinic_id = c.clinic_id
GROUP BY c.clinic_id, c.clinic_name, c.city
HAVING COUNT(*) >= 95
ORDER BY no_show_pct DESC;

-- Task 2.2: all eight clinics (remove HAVING)
SELECT c.clinic_name, c.city, COUNT(*) AS appointments,
       SUM(a.no_show) AS no_shows,
       ROUND(100.0 * SUM(a.no_show) / COUNT(*), 1) AS no_show_pct
FROM appointments a JOIN clinics c ON a.clinic_id = c.clinic_id
GROUP BY c.clinic_id, c.clinic_name, c.city
ORDER BY no_show_pct DESC;

-- Task 2.3 lead-time bands
SELECT CASE
         WHEN lead_days <= 7 THEN '1-7'
         WHEN lead_days <= 14 THEN '8-14'
         WHEN lead_days <= 30 THEN '15-30'
         ELSE '31+'
       END AS lead_band,
       COUNT(*) AS appointments, SUM(no_show) AS no_shows,
       ROUND(100.0 * SUM(no_show) / COUNT(*), 1) AS no_show_pct
FROM appointments
GROUP BY lead_band
ORDER BY MIN(lead_days);

-- Task 2.4 monthly trend and percentage-point change
WITH monthly AS (
    SELECT SUBSTR(appt_date, 1, 7) AS month,
           COUNT(*) AS appointments,
           100.0 * SUM(no_show) / COUNT(*) AS no_show_pct
    FROM appointments
    GROUP BY SUBSTR(appt_date, 1, 7)
)
SELECT month, appointments, ROUND(no_show_pct, 1) AS no_show_pct,
       ROUND(no_show_pct - LAG(no_show_pct) OVER (ORDER BY month), 1) AS change_pp
FROM monthly ORDER BY month;

-- Task 2.5 clinic rank within city vs overall
WITH clinic_rates AS (
    SELECT c.clinic_name AS clinic, c.city,
           100.0 * SUM(a.no_show) / COUNT(*) AS no_show_pct
    FROM appointments a JOIN clinics c ON a.clinic_id = c.clinic_id
    GROUP BY c.clinic_id, c.clinic_name, c.city
)
SELECT clinic, city, ROUND(no_show_pct, 1) AS no_show_pct,
       RANK() OVER (PARTITION BY city ORDER BY no_show_pct DESC) AS rank_in_city,
       CASE WHEN no_show_pct > (SELECT 100.0 * SUM(no_show) / COUNT(*) FROM appointments) THEN 'above'
            WHEN no_show_pct < (SELECT 100.0 * SUM(no_show) / COUNT(*) FROM appointments) THEN 'below'
            ELSE 'equal' END AS vs_overall
FROM clinic_rates ORDER BY city, rank_in_city;
