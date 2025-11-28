# Case 5: Human Approval + SQS + DynamoDB

## ¿Qué hace este caso?

Sistema de aprobación donde una solicitud se guarda en DynamoDB, se envía a una cola SQS para revisión humana, y el workflow espera hasta que un humano apruebe o rechace la solicitud actualizando DynamoDB.

**Escenario:** Un empleado solicita un reembolso. El sistema guarda la solicitud, la envía a una cola para que un manager la revise, y espera hasta que el manager apruebe o rechace actualizando el estado en DynamoDB.

## Conceptos que aprenderás

- **Human Approval Pattern**: Workflows que esperan intervención humana
- **Wait State**: Pausar el workflow por un tiempo determinado
- **DynamoDB Integration**: Leer y actualizar datos directamente
- **SQS Integration**: Enviar mensajes a colas
- **Polling Pattern**: Verificar periódicamente el estado hasta que cambie

## Estructura del proyecto

```
case-5/
├── state-machine.json      # Definición del workflow
├── index-create-request.js # Lambda: Crea la solicitud
├── deploy.sh               # Script para desplegar
├── cleanup.sh              # Script para limpiar
└── package.json            # Dependencias
```

## Cómo ejecutarlo

### 1. Despliega el workflow

```bash
cd case-5
./deploy.sh
```

Este script crea:
- 1 tabla DynamoDB (solicitudes)
- 1 cola SQS (aprobaciones)
- 1 función Lambda
- 1 State Machine
- Todos los permisos IAM necesarios

### 2. Ejecuta el workflow

```bash
aws stepfunctions start-execution \
  --state-machine-arn <ARN_DE_TU_STATE_MACHINE> \
  --profile refactoring \
  --region us-east-1 \
  --input '{
    "requestId": "REQ-001",
    "requesterName": "John Doe",
    "amount": 500,
    "reason": "Travel expenses"
  }'
```

### 3. Aprobar o rechazar manualmente

El workflow esperará hasta que actualices el estado en DynamoDB. Para aprobar:

```bash
aws dynamodb update-item \
  --table-name aws-training-stepfunctions-case-5-requests \
  --key '{"requestId": {"S": "REQ-001"}}' \
  --update-expression 'SET #status = :status, approverComment = :comment' \
  --expression-attribute-names '{"#status": "status"}' \
  --expression-attribute-values '{
    ":status": {"S": "APPROVED"},
    ":comment": {"S": "Approved by manager"}
  }' \
  --profile refactoring \
  --region us-east-1
```

Para rechazar:

```bash
aws dynamodb update-item \
  --table-name aws-training-stepfunctions-case-5-requests \
  --key '{"requestId": {"S": "REQ-001"}}' \
  --update-expression 'SET #status = :status, approverComment = :comment' \
  --expression-attribute-names '{"#status": "status"}' \
  --expression-attribute-values '{
    ":status": {"S": "REJECTED"},
    ":comment": {"S": "Amount exceeds limit"}
  }' \
  --profile refactoring \
  --region us-east-1
```

### 4. Verifica el resultado

```bash
aws stepfunctions describe-execution \
  --execution-arn <EXECUTION_ARN> \
  --profile refactoring \
  --region us-east-1 | jq .output
```

### 5. Limpia los recursos

```bash
./cleanup.sh
```

## ¿Cómo funciona por dentro?

### Flujo del workflow

```
Input: {"requestId": "REQ-001", "requesterName": "John", "amount": 500, "reason": "Travel"}
    ↓
CrearSolicitud (Lambda)
    ↓
GuardarSolicitudPendiente (DynamoDB directo)
    ↓
EnviarAColaAprobacion (SQS directo)
    ↓
EsperarAprobacion (Wait 10 segundos)
    ↓
VerificarEstado (DynamoDB getItem directo)
    ↓
DecidirAccion (Choice)
    ├─ status = "APPROVED" → AprobarSolicitud → Fin ✅
    ├─ status = "REJECTED" → RechazarSolicitud → Fin ❌
    └─ status = "PENDING_APPROVAL" → EsperarMasTiempo (5s) → VerificarEstado (loop)
```

### Estados clave

**Wait State:**
```json
{
  "Type": "Wait",
  "Seconds": 10
}
```

**Polling Pattern:**
El workflow verifica el estado cada 10 segundos. Si aún está pendiente, espera 5 segundos más y vuelve a verificar.

**Choice con múltiples condiciones:**
```json
{
  "Type": "Choice",
  "Choices": [
    {"Variable": "$.status", "StringEquals": "APPROVED", "Next": "AprobarSolicitud"},
    {"Variable": "$.status", "StringEquals": "REJECTED", "Next": "RechazarSolicitud"}
  ],
  "Default": "EsperarMasTiempo"
}
```

## Ejemplo de outputs

**Solicitud aprobada:**
```json
{
  "requestId": "REQ-001",
  "status": "APPROVED",
  "message": "Request approved successfully",
  "approverComment": "Approved by manager"
}
```

**Solicitud rechazada:**
```json
{
  "requestId": "REQ-001",
  "status": "REJECTED",
  "message": "Request rejected",
  "approverComment": "Amount exceeds limit"
}
```

## Casos de uso reales

- Aprobación de reembolsos
- Aprobación de gastos
- Revisión de solicitudes de acceso
- Aprobación de cambios en producción
- Workflows que requieren supervisión humana

## Notas importantes

- El workflow espera hasta que el estado cambie a "APPROVED" o "REJECTED"
- En producción, podrías usar Task Tokens para un patrón más robusto
- El tiempo de espera es configurable según tus necesidades
- SQS se usa para notificar que hay una solicitud pendiente

## Recursos adicionales

- [Wait State](https://docs.aws.amazon.com/step-functions/latest/dg/amazon-states-language-wait-state.html)
- [Human Approval Patterns](https://docs.aws.amazon.com/step-functions/latest/dg/connect-to-resource.html#connect-wait-token)
- [SQS Integration](https://docs.aws.amazon.com/step-functions/latest/dg/connect-sqs.html)
