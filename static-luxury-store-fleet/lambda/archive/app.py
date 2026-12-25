import json, os, datetime, boto3
s3=boto3.client('s3')
def decode(v):
 if 'S' in v:return v['S']
 if 'N' in v:return int(v['N']) if '.' not in v['N'] else float(v['N'])
 if 'BOOL' in v:return v['BOOL']
 if 'M' in v:return {k:decode(x) for k,x in v['M'].items()}
 if 'L' in v:return [decode(x) for x in v['L']]
 return None
def handler(event, context):
 for r in event['Records']:
  if r['eventName'] not in ('INSERT','MODIFY'): continue
  item={k:decode(v) for k,v in r['dynamodb']['NewImage'].items()}; day=datetime.datetime.now(datetime.timezone.utc).strftime('%Y/%m/%d')
  key=f"orders/{day}/{item['store_id']}/{item['order_id']}-{r['eventID']}.json"
  s3.put_object(Bucket=os.environ['ARCHIVE_BUCKET'],Key=key,Body=json.dumps(item).encode(),ContentType='application/json',ServerSideEncryption='aws:kms',SSEKMSKeyId=os.environ['KMS_KEY_ARN'])
 return {'archived':len(event['Records'])}
