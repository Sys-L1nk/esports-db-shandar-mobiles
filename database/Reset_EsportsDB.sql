/* Utility script, not part of the lab submission.
   Run this only when you want to start over and run EsportsDB.sql again.
   It removes the database and the two logins that EsportsDB.sql creates. */

USE master;
GO

IF DB_ID('EsportsDB') IS NOT NULL
BEGIN
    ALTER DATABASE EsportsDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE EsportsDB;
END;
GO

IF SUSER_ID('esports_app') IS NOT NULL     DROP LOGIN esports_app;
IF SUSER_ID('esports_analyst') IS NOT NULL DROP LOGIN esports_analyst;
GO
