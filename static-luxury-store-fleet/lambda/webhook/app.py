import json, os, time, hmac, hashlib
import boto3
ddb=boto3.resource('dynamodb')
def handler(event, context):
 # Replace with the selected provider's official webhook verification library.
 secret=os.getenv('MOCK_WEBHOOK_SECRET','development-only'); raw=event.get('body',''); sig=(event.get('headers') or {}).get('x-mock-signature','')
 expected=hmac.new(secret.encode(),raw.encode(),hashlib.sha256).hexdigest()
 if not hmac.compare_digest(sig,expected): return {'statusCode':400,'body':'invalid signature'}
 payload=json.loads(raw); oid=payload['order_id']; status=payload.get('status','paid')
 ddb.Table(os.environ['ORDERS_TABLE']).update_item(Key={'order_id':oid},UpdateExpression='SET #s=:s, payment_reference=:r, updated_at=:u',ExpressionAttributeNames={'#s':'status'},ExpressionAttributeValues={':s':status,':r':payload.get('payment_reference','mock'),':u':int(time.time())})
 return {'statusCode':200,'body':'ok'}
