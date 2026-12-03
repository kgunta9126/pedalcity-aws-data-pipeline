# CloudWatch Alarms

## Glue Job Failure Alarm

| Setting | Value |
|---|---|
| **Alarm Name** | pedalcity-glue-job-failure |
| **Metric** | Glue job failed runs |
| **Jobs Monitored** | pedalcity-clean-stations, pedalcity-clean-trips |
| **Threshold** | >= 1 failure |
| **Period** | 5 minutes |
| **Action** | SNS notification |
