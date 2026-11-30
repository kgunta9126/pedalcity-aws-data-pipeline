# Pipeline Challenges and Lessons Learned

## Data Quality Validation

Validation rules were applied before writing output records so that invalid data could be separated from records suitable for analytics.

## Quarantine Routing

Records with failed quality checks and unmatched station references were written to separate quarantine locations to preserve auditability and avoid contaminating the cleaned dataset.

## Glue DynamicFrames and DataFrames

PySpark DataFrames and AWS Glue DynamicFrames can be converted as needed when applying transformations or quality rules.

## Referencing Station Data

Station lookups require consistently typed and normalized station identifiers. Data types should be confirmed before joining trip and station datasets.

## Crawl and Catalog Outputs

Crawlers should be run after the pipeline writes results so that Athena can query the Parquet outputs through the AWS Glue Data Catalog.

## Lessons Learned

- Separate clean and quarantine outputs early in the pipeline.
- Preserve failed records for debugging and reconciliation.
- Validate joins and key data types before writing analytics-ready data.
- Partition output data to improve query efficiency.
- Document the pipeline's rules and data layout for future maintenance.
