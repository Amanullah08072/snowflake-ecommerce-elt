# Connecting S3 to Snowflake — step by step

I tried two approaches to connect Snowflake to S3. The first — Storage
Integration with IAM role trust — is the AWS-recommended production
pattern, but I couldn't get `sts:AssumeRole` to succeed even after fixing
every configuration item I could identify. I've documented that attempt
below because the debugging itself is useful, then documented the approach
that actually worked for this PoC: an IAM user with access keys passed
directly to the Snowflake stage.

## 1. Approach attempted first: Storage Integration + IAM role (unresolved)

**IAM policy** (attached to the role):
```json
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Sid": "VisualEditor0",
            "Effect": "Allow",
            "Action": [
                "s3:GetObject",
                "s3:ListBucket",
                "s3:GetBucketLocation",
                "s3:GetObjectVersion"
            ],
            "Resource": [
                "arn:aws:s3:::amanullah-snowflake-poc-bucket",
                "arn:aws:s3:::amanullah-snowflake-poc-bucket/*"
            ]
        },
        {
            "Effect": "Allow",
            "Action": "sts:AssumeRole",
            "Resource": "arn:aws:iam::123456789012:role/snowflake_s3_read_role"
        }
    ]
}
```

**Trust relationship** on `snowflake_s3_read_role`:
```json
{
    "Version": "2012-10-17",
    "Statement": [
        {
            "Effect": "Allow",
            "Principal": {
                "AWS": "arn:aws:iam::759729569312:user/hf9z1000-s"
            },
            "Action": "sts:AssumeRole",
            "Condition": {
                "StringEquals": {
                    "sts:ExternalId": "<redacted>"
                }
            }
        }
    ]
}
```

**Storage integration in Snowflake:**
```sql
CREATE OR REPLACE STORAGE INTEGRATION s3_integration
TYPE = EXTERNAL_STAGE
STORAGE_PROVIDER = 'S3'
ENABLED = TRUE
STORAGE_AWS_ROLE_ARN = 'arn:aws:iam::123456789012:role/snowflake_s3_read_role'
STORAGE_ALLOWED_LOCATIONS = ('s3://amanullah-snowflake-poc-bucket/');
```

### Issue 1: `sts:AssumeRole` access denied

```
Error assuming AWS_ROLE: User: arn:aws:iam::759729569312:user/hf9z1000-s
is not authorized to perform: sts:AssumeRole on resource:
arn:aws:iam::123456789012:role/snowflake_s3_read_role
```

**Debugging steps:**
- Verified `STORAGE_AWS_IAM_USER_ARN` and `STORAGE_AWS_EXTERNAL_ID` from
  `DESC INTEGRATION` matched the trust policy exactly — they did.
- Tested `aws sts assume-role` from AWS CloudShell using my own admin user
  against the same role. It correctly returned `AccessDenied`, confirming
  the role and policy syntax were valid and the trust condition was working
  as designed (it was only supposed to allow Snowflake's user, not mine).
  This ruled out a policy syntax issue and pointed toward an account or
  region level setting instead.

**Cause found:** My Snowflake account is hosted in AWS `ap-southeast-7`
(Thailand) — a newer AWS region. The Security Token Service (STS) endpoint
for that region was inactive by default in my AWS account
(IAM → Account settings → STS → region list), which can prevent an external
account from obtaining temporary credentials in that region.

**Fix applied:** Activated the STS endpoint for `ap-southeast-7`.

**Result:** The `AssumeRole` error persisted after activation, with every
value I could check matching on both sides. Rather than block the whole PoC
on this, I moved to the access-key approach below to keep moving, and left
this as a follow-up to revisit.

### Issue 2: Region mismatch between Snowflake account and S3 bucket

**Cause:** My first S3 bucket was created in `eu-north-1` (Stockholm) while
my Snowflake account is in `ap-southeast-7` (Thailand) — mismatched regions.

**Fix:** Created a new bucket in `ap-southeast-1` (Singapore), the closest
supported region to my Snowflake account, and re-pointed the stage and IAM
policy to it.

## 2. Approach that actually worked: IAM user + access keys

For this PoC I used an IAM user with an access key passed directly in the
Snowflake stage definition. This is simpler to set up than a storage
integration but less secure for production, since the credentials live on
the stage object itself rather than being brokered through a role. In a
production setting I'd keep debugging the storage integration / role
approach, or open a support case with Snowflake/AWS about the region-level
`AssumeRole` behaviour.

```sql
CREATE OR REPLACE STAGE s3_stage
URL = 's3://amanullah-snowflake-poc-bucket/'
CREDENTIALS = (
    AWS_KEY_ID = '<redacted>'
    AWS_SECRET_KEY = '<redacted>'
)
FILE_FORMAT = my_csv_format;
```

**Security note:** these access keys were rotated immediately after being
briefly exposed during troubleshooting, and are never committed to this
repo. Use environment variables or a secrets manager beyond a personal
learning PoC.

## 3. File format + external stage

```sql
CREATE FILE FORMAT my_csv_format
TYPE = 'CSV'
FIELD_DELIMITER = ','
SKIP_HEADER = 1
FIELD_OPTIONALLY_ENCLOSED_BY = '"';
```

## 4. Verifying the connection

```sql
LIST @s3_stage;
```

## 5. Next step

Revisit the Storage Integration + IAM role approach for production-grade
security — worth checking Snowflake/AWS documentation or support on why STS
activation didn't resolve `AssumeRole` for the `ap-southeast-7` region
specifically.
