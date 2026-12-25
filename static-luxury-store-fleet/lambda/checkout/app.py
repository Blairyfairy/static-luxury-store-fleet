import json, os, uuid, time
import boto3
from decimal import Decimal
s3=boto3.client('s3'); ddb=boto3.resource('dynamodb')

def response(code, body): return {'statusCode':code,'headers':{'content-type':'application/json','access-control-allow-origin':os.getenv('ALLOWED_ORIGIN','*')},'body':json.dumps(body)}
def handler(event, context):
 try: body=json.loads(event.get('body') or '{}'); store=body['store_id']; sku=body['sku']; qty=max(1,min(int(body.get('quantity',1)),10))
 except Exception: return response(400,{'message':'Invalid checkout request'})
 catalog=json.loads(s3.get_object(Bucket=os.environ['CATALOG_BUCKET'],Key='catalog/catalog.json')['Body'].read())
 product=next((p for p in catalog['products'] if p['sku']==sku),None)
 if not product or product.get('inventory',0)<qty: return response(409,{'message':'Product unavailable'})
 order_id=str(uuid.uuid4()); amount=product['price_cents']*qty; now=int(time.time())
 ddb.Table(os.environ['ORDERS_TABLE']).put_item(Item={'order_id':order_id,'store_id':store,'status':'checkout_created','sku':sku,'quantity':qty,'amount_cents':amount,'currency':catalog.get('currency','USD'),'created_at':now})
 mode=os.getenv('PAYMENT_MODE','mock')
 if mode=='mock':
  base=os.environ['MOCK_CHECKOUT_URL'].rstrip('/'); url=f'{base}/?order_id={order_id}&amount={amount}'
  return response(200,{'order_id':order_id,'checkout_url':url,'mode':'mock'})
 # Production adapter point: create a hosted checkout session server-side using a provider secret from Secrets Manager.
 return response(501,{'message':'Configure the hosted payment provider adapter','order_id':order_id})
