CREATE DATABASE CairoMetroDB;
GO
USE CairoMetroDB;
GO

CREATE TABLE Lines (
line_id int primary key ,
line_name VARCHAR(100)
);

CREATE TABLE Stations (
station_id int primary key ,
station_ar nVARCHAR(150),
station_en VARCHAR(150),
is_interchange VARCHAR(50)
);
CREATE TABLE Station_Lines (
station_line_id varchar(50)primary key ,
station_id int,
line_id int
);
CREATE TABLE Trips (
trip_id int primary key,
line_id int,
[date] VARCHAR(50),
[year] int,
[month] int,
[day] int,
departure_hour int,
[clean direction] VARCHAR(50),
[clean_delay_minutes] int
);
CREATE TABLE Station_Activity (
activity_id int primary key ,
station_line_id varchar (50),
[date] VARCHAR(50),
[year] int,
[month] int,
[day] int,
[hour] int,
passenger_entries int,
passenger_exits int,
ticket_category VARCHAR(100)
);
 
CREATE TABLE Incidents (
activity_id int,
incident_id int primary key ,
incident_type VARCHAR(150),
resolution_minutes float
);

USE CairoMetroDB;
GO

-- 1. Lines
BULK INSERT Lines
FROM 'C:\Users\store\Downloads\Lines.csv'
WITH (
FIRSTROW = 2,
FIELDTERMINATOR = ',',
ROWTERMINATOR = '0x0a',
CODEPAGE = '65001',
TABLOCK
);

-- 2. Stations
BULK INSERT Stations
FROm'C:\Users\store\Downloads\Stations.csv'
WITH (
FIRSTROW = 2,
FIELDTERMINATOR = ',',
ROWTERMINATOR = '0x0a',
CODEPAGE = '65001',
TABLOCK
);

-- 3. Station_Lines


BULK INSERT Station_Lines
FROM 'C:\Users\store\Downloads\Station_Lines.csv'
WITH (
FIRSTROW = 2,
FIELDTERMINATOR = ',',
ROWTERMINATOR = '0x0a',
CODEPAGE = '65001',
TABLOCK
);




-- 4. Trips
BULK INSERT Trips
FROM 'C:\Users\store\Downloads\Trips.csv'
WITH (
FIRSTROW = 2,
FIELDTERMINATOR = ',',
ROWTERMINATOR = '0x0a',
CODEPAGE = '65001',
TABLOCK
);

-- 5. Station_Activity
BULK INSERT Station_Activity
FROM 'C:\Users\store\Downloads\Station_Activity.csv'
WITH (
FIRSTROW = 2,
FIELDTERMINATOR = ',',
ROWTERMINATOR = '0x0a',
CODEPAGE = '65001',
TABLOCK
);

-- 6. Incidents
BULK INSERT Incidents
FROM 'C:\Users\store\Downloads\Incidents.csv'
WITH (
FIRSTROW = 2,
FIELDTERMINATOR = ',',
ROWTERMINATOR = '0x0a',
CODEPAGE = '65001',
KEEPNULLS,
TABLOCK
);
GO

USE CairoMetroDB;
GO

-- 1. مؤشرات الأداء الرئيسية (KPIs) وحصة أعلى 3 ساعات ذروة
-- يحسب إجمالي الدخول والخروج وعدد الرحلات ومتوسط الدخول ونسبة أعلى 3 ساعات ذروة
WITH HourlyEntries AS (
SELECT 
[hour],
SUM(passenger_entries) AS hour_entries
FROM Station_Activity
GROUP BY [hour]
),
TopPeakHours AS (
SELECT TOP 3 [hour]
FROM HourlyEntries
ORDER BY hour_entries DESC
)
SELECT 
(SELECT SUM(passenger_entries) FROM Station_Activity) AS total_entries,
(SELECT SUM(passenger_exits) FROM Station_Activity) AS total_exits,
(SELECT COUNT(*) FROM Trips) AS total_trips,
(SELECT AVG(CAST(passenger_entries AS FLOAT)) FROM Station_Activity) AS avg_entries_per_record,
CAST(
100.0 * (
SELECT SUM(hour_entries) 
FROM HourlyEntries 
WHERE [hour] IN (SELECT [hour] FROM TopPeakHours)
) / NULLIF((SELECT SUM(passenger_entries) FROM Station_Activity), 0)
AS DECIMAL(5,2)) AS peak_3_hours_share_pct;
GO

-- 2. تصنيف فترات اليوم وأوقات الذروة (باستخدام CASE)
-- يقسم ساعات اليوم إلى ذروة صباحية (7-9)، ذروة مسائية (16-19)، وباقي الساعات
SELECT 
CASE 
WHEN sa.[hour] BETWEEN 7 AND 9 THEN 'Morning Peak (7-9)'
WHEN sa.[hour] BETWEEN 16 AND 19 THEN 'Evening Peak (16-19)'
ELSE 'Off-Peak / Regular'
END AS time_period,
COUNT(*) AS records_count,
SUM(sa.passenger_entries) AS total_entries,
AVG(CAST(sa.passenger_entries AS FLOAT)) AS avg_entries
FROM Station_Activity sa
GROUP BY 
CASE 
WHEN sa.[hour] BETWEEN 7 AND 9 THEN 'Morning Peak (7-9)'
WHEN sa.[hour] BETWEEN 16 AND 19 THEN 'Evening Peak (16-19)'
ELSE 'Off-Peak / Regular'
END
ORDER BY total_entries DESC;
GO

-- 3. إجمالي دخول وخروج الركاب حسب الخط (باستخدام JOIN)
-- يربط نشاط المحطات بالخطوط لعرض إجمالي الدخول والخروج والحركة لكل خط
SELECT 
l.line_name,
SUM(sa.passenger_entries) AS total_entries,
SUM(sa.passenger_exits) AS total_exits,
SUM(sa.passenger_entries + sa.passenger_exits) AS total_traffic
FROM Station_Activity sa
JOIN Station_Lines sl ON sa.station_line_id = sl.station_line_id
JOIN Lines l ON sl.line_id = l.line_id
GROUP BY l.line_name
ORDER BY total_traffic DESC;
GO

-- 4. تغيّر أعداد الركاب حسب السنة والشهر والخط
-- يوضح حركة الدخول والخروج لكل خط عبر السنوات والشهور
SELECT 
sa.[year],
sa.[month],
l.line_name,
SUM(sa.passenger_entries) AS total_entries,
SUM(sa.passenger_exits) AS total_exits
FROM Station_Activity sa
JOIN Station_Lines sl ON sa.station_line_id = sl.station_line_id
JOIN Lines l ON sl.line_id = l.line_id
GROUP BY sa.[year], sa.[month], l.line_name
ORDER BY sa.[year], sa.[month], l.line_name;
GO

-- 5. أكثر 10 محطات كثافة في دخول الركاب
-- يعرض أعلى 10 محطات دخولًا للركاب بالاسم العربي والإنجليزي والخط
SELECT TOP 10
s.station_ar,
s.station_en,
l.line_name,
SUM(sa.passenger_entries) AS total_entries
FROM Station_Activity sa
JOIN Station_Lines sl ON sa.station_line_id = sl.station_line_id
JOIN Stations s ON sl.station_id = s.station_id
JOIN Lines l ON sl.line_id = l.line_id
GROUP BY s.station_ar, s.station_en, l.line_name
ORDER BY total_entries DESC;
GO

-- 6. المحطات الأعلى من المتوسط العام (باستخدام Subquery)
-- يعرض المحطات التي يتجاوز إجمالي دخولها متوسط الدخول العام للمحطات
SELECT 
s.station_ar,
s.station_en,
l.line_name,
SUM(sa.passenger_entries) AS station_total_entries
FROM Station_Activity sa
JOIN Station_Lines sl ON sa.station_line_id = sl.station_line_id
JOIN Stations s ON sl.station_id = s.station_id
JOIN Lines l ON sl.line_id = l.line_id
GROUP BY s.station_ar, s.station_en, l.line_name
HAVING SUM(sa.passenger_entries) > (
SELECT AVG(station_sum)
FROM (
SELECT SUM(passenger_entries) AS station_sum
FROM Station_Activity
GROUP BY station_line_id
) AS StationTotals
)
ORDER BY station_total_entries DESC;
GO