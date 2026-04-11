create or replace file format ecom_csv_format
  type = 'CSV'
  field_delimiter = ','
  skip_header = 1
  field_optionally_enclosed_by = '"'
  null_if = ('NULL', 'null');