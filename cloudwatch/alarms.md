# CloudWatch Alarms

## Step Functions Execution Failure Alarm

| Setting | Value |
|---|---|
| **Alarm Name** | pedalcity-execution-failed |
| **Metric** | ExecutionsFailed |
| **Namespace** | AWS/States |
| **Resource Monitored** | pedalcity-etl-pipeline (State Machine) |
| **Threshold** | > 1 failed execution |
| **Period** | 5 minutes |
| **SNS Topic** | pedalcity-pipeline-alerts |
| **State** | INSUFFICIENT_DATA (no executions yet) |
