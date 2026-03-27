```
export APP_URL=$(kubectl get svc adk-agent -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
```

```
curl -X GET $APP_URL/list-apps
```

```
curl -X POST \
    $APP_URL/apps/python_sandbox_on_adk/users/user_123/sessions/session_abc \
    -H "Content-Type: application/json" \
    -d '{}'
```

```
curl -X POST $APP_URL/run_sse \
    -H "Content-Type: application/json" \
    -d '{
    "app_name": "python_sandbox_on_adk",
    "user_id": "user_123",
    "session_id": "session_abc",
    "new_message": {
        "role": "user",
        "parts": [{
        "text": "Generate a python script to calculate the sum of the first 50 prime numbers."
        }]
    },
    "streaming": false
    }'
```