import json, os, boto3
from boto3.dynamodb.conditions import Attr
table=boto3.resource('dynamodb').Table(os.environ['ORDERS_TABLE'])
def handler(event, context):
 q=event.get('queryStringParameters') or {}; store=q.get('store_id'); limit=min(int(q.get('limit',50)),100)
 if store: data=table.scan(FilterExpression=Attr('store_id').eq(store),Limit=limit)
 else: data=table.scan(Limit=limit)
 return {'statusCode':200,'headers':{'content-type':'application/json'},'body':json.dumps({'items':data.get('Items',[])},default=str)}
