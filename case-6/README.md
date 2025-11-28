# Case 6: API Gateway + Step Functions - Endpoint HTTP

## ¿Qué hace este caso?

Mismo flujo que el Case 4 (procesar lista de emails y notificar), pero ahora puedes invocar el workflow a través de un **endpoint HTTP de API Gateway** en lugar de usar AWS CLI.

**Escenario:** Tienes una aplicación web o móvil que necesita procesar emails. En lugar de usar AWS CLI, simplemente haces un POST HTTP al endpoint y el workflow se ejecuta automáticamente.

## Conceptos que aprenderás

- **API Gateway Integration**: Invocar Step Functions desde HTTP
- **REST API**: Crear endpoints HTTP para tus workflows
- **API Gateway + Step Functions**: Integración directa sin Lambda intermediaria
- **Mismo flujo del Case 4**: Map State + SNS

## Estructura del proyecto

```
case-6/
├── state-machine.json        # Definición del workflow (igual que Case 4)
├── index-process-email.js    # Lambda: Procesa un email individual
├── index-generate-summary.js # Lambda: Genera resumen de todos
├── deploy.sh                 # Script para desplegar (incluye API Gateway)
├── cleanup.sh                # Script para limpiar (incluye API Gateway)
└── package.json              # Dependencias
```

## Cómo ejecutarlo

### 1. Despliega el workflow

```bash
cd case-6
./deploy.sh
```

Este script crea:
- 1 topic SNS (notificaciones)
- 2 funciones Lambda
- 1 State Machine
- 1 API Gateway REST API con endpoint POST
- Todos los permisos IAM necesarios

### 2. Ejecuta el workflow vía HTTP

**Opción 1: Usando curl**
```bash
curl -X POST 'https://<API_ID>.execute-api.us-east-1.amazonaws.com/prod/process-emails' \
  -H 'Content-Type: application/json' \
  -d '{
    "emails": [
      {"email": "user1@example.com", "message": "Hello User 1"},
      {"email": "user2@example.com", "message": "Hello User 2"},
      {"email": "user3@example.com", "message": "Hello User 3"}
    ]
  }'
```

**Opción 2: Usando AWS CLI (alternativa)**
```bash
aws stepfunctions start-execution \
  --state-machine-arn <ARN_DE_TU_STATE_MACHINE> \
  --profile refactoring \
  --region us-east-1 \
  --input '{
    "emails": [
      {"email": "user1@example.com", "message": "Hello 1"},
      {"email": "user2@example.com", "message": "Hello 2"},
      {"email": "user3@example.com", "message": "Hello 3"}
    ]
  }'
```

### 3. Verifica el resultado

El endpoint HTTP devuelve inmediatamente el ARN de ejecución:

```json
{
  "executionArn": "arn:aws:states:us-east-1:...",
  "startDate": 1764292050111
}
```

**Nota:** `startDate` es un timestamp en milisegundos (número), no una fecha formateada.

Para ver el resultado completo:

```bash
aws stepfunctions describe-execution \
  --execution-arn <EXECUTION_ARN> \
  --profile refactoring \
  --region us-east-1 | jq .output
```

### 4. Limpia los recursos

```bash
./cleanup.sh
```

## ¿Cómo funciona por dentro?

### Flujo del workflow

```
HTTP POST Request
    ↓
API Gateway Endpoint (/process-emails)
    ↓
Step Functions State Machine (StartExecution)
    ↓
ProcesarEmails (Map State)
    ├─ ProcesarEmail → email1
    ├─ ProcesarEmail → email2
    └─ ProcesarEmail → email3
    ↓
GenerarResumen (Lambda)
    ↓
EnviarNotificacion (SNS directo)
```

### Integración API Gateway → Step Functions

**Request Template:**
```json
{
  "stateMachineArn": "${STATE_MACHINE_ARN}",
  "input": "$util.escapeJavaScript($input.json('$'))"
}
```

API Gateway toma el body del request HTTP y lo pasa directamente como input al Step Functions.

**Response Template:**
```
$input.json('$')
```

API Gateway pasa directamente la respuesta de Step Functions (que incluye `executionArn` y `startDate` como timestamp en milisegundos).

### Permisos necesarios

API Gateway necesita permisos para invocar Step Functions:

```json
{
  "Effect": "Allow",
  "Action": ["states:StartExecution"],
  "Resource": "${STATE_MACHINE_ARN}"
}
```

## Ejemplo de uso

**Request HTTP:**
```bash
curl -X POST 'https://abc123.execute-api.us-east-1.amazonaws.com/prod/process-emails' \
  -H 'Content-Type: application/json' \
  -d '{
    "emails": [
      {"email": "user1@example.com", "message": "Hello 1"},
      {"email": "user2@example.com", "message": "Hello 2"}
    ]
  }'
```

**Response inmediato:**
```json
{
  "executionArn": "arn:aws:states:us-east-1:123456789012:execution:aws-training-stepfunctions-case-6:abc-123",
  "startDate": 1764292050111
}
```

**Nota:** `startDate` es un timestamp en milisegundos (número), no una fecha formateada.

**Resultado final (después de procesar):**
```json
{
  "summary": {
    "total": 2,
    "successful": 2,
    "failed": 0,
    "generatedAt": "2025-01-17T15:30:46.500Z"
  },
  "details": [...]
}
```

## Casos de uso reales

- Aplicaciones web que necesitan procesar datos
- Integraciones con sistemas externos vía HTTP
- Webhooks que disparan workflows
- APIs públicas para procesamiento asíncrono
- Frontend que invoca workflows serverless

## Ventajas de usar API Gateway

- **Accesible desde cualquier lugar**: No necesitas AWS CLI
- **Integración fácil**: Cualquier aplicación puede hacer HTTP POST
- **Escalable**: API Gateway maneja el tráfico automáticamente
- **Monitoreo**: CloudWatch metrics integrados
- **Seguridad**: Puedes agregar autenticación (API Keys, Cognito, etc.)

## Recursos adicionales

- [API Gateway Integration con Step Functions](https://docs.aws.amazon.com/step-functions/latest/dg/tutorial-api-gateway.html)
- [API Gateway REST API](https://docs.aws.amazon.com/apigateway/latest/developerguide/apigateway-rest-api.html)
- [Request/Response Templates](https://docs.aws.amazon.com/apigateway/latest/developerguide/api-gateway-mapping-template-reference.html)

