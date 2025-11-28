# Case 4: Map State + SNS - Procesar Lista y Notificar

## ¿Qué hace este caso?

Procesa una lista de emails (cada uno independientemente) y al final envía una notificación SNS con el resumen de todos los procesados.

**Escenario:** Tienes una lista de usuarios a los que necesitas enviar un mensaje. Procesas cada email (validación, formateo, etc.) y al terminar todos, envías una notificación indicando cuántos se procesaron exitosamente.

## Conceptos que aprenderás

- **Map State**: Procesar cada elemento de un array de forma independiente
- **MaxConcurrency**: Controlar cuántos elementos se procesan simultáneamente
- **SNS Integration**: Enviar notificaciones directamente desde Step Functions
- **Error Handling en Map**: Manejar errores individuales sin detener todo el proceso

## Estructura del proyecto

```
case-4/
├── state-machine.json        # Definición del workflow
├── index-process-email.js    # Lambda: Procesa un email individual
├── index-generate-summary.js # Lambda: Genera resumen de todos
├── deploy.sh                 # Script para desplegar
├── cleanup.sh                # Script para limpiar
└── package.json              # Dependencias
```

## Cómo ejecutarlo

### 1. Despliega el workflow

```bash
cd case-4
./deploy.sh
```

Este script crea:
- 1 topic SNS (notificaciones)
- 2 funciones Lambda
- 1 State Machine
- Todos los permisos IAM necesarios

### 2. Ejecuta el workflow

```bash
aws stepfunctions start-execution \
  --state-machine-arn <ARN_DE_TU_STATE_MACHINE> \
  --profile refactoring \
  --region us-east-1 \
  --input '{
    "emails": [
      {"email": "user1@example.com", "message": "Hello User 1"},
      {"email": "user2@example.com", "message": "Hello User 2"},
      {"email": "user3@example.com", "message": "Hello User 3"}
    ]
  }'
```

### 3. Verifica el resultado

```bash
aws stepfunctions describe-execution \
  --execution-arn <EXECUTION_ARN> \
  --profile refactoring \
  --region us-east-1 | jq .output
```

**Ver notificaciones en SNS:**
Las notificaciones se envían al topic SNS. Puedes suscribirte con email o SQS para recibirlas.

### 4. Limpia los recursos

```bash
./cleanup.sh
```

## ¿Cómo funciona por dentro?

### Flujo del workflow

```
Input: {"emails": [email1, email2, email3]}
    ↓
ProcesarEmails (Map State)
    ├─ ProcesarEmail → email1 (procesado)
    ├─ ProcesarEmail → email2 (procesado)  } Hasta 3 simultáneos
    └─ ProcesarEmail → email3 (procesado)
    ↓
Resultado: [resultado1, resultado2, resultado3]
    ↓
GenerarResumen (Lambda) → Resumen
    ↓
EnviarNotificacion (SNS directo) → Notificación enviada
```

### Configuración de Map

```json
{
  "Type": "Map",
  "ItemsPath": "$.emails",
  "MaxConcurrency": 3,
  "Iterator": {
    "StartAt": "ProcesarEmail",
    "States": {...}
  }
}
```

- `ItemsPath`: Array a procesar
- `MaxConcurrency`: Máximo de elementos procesados simultáneamente
- `Iterator`: Workflow que se ejecuta para cada elemento

### Integración directa con SNS

```json
{
  "Type": "Task",
  "Resource": "arn:aws:states:::sns:publish",
  "Parameters": {
    "TopicArn": "${NotificationTopicArn}",
    "Subject": "Email Processing Complete",
    "Message.$": "States.JsonToString($)"
  }
}
```

## Ejemplo de outputs

```json
{
  "summary": {
    "total": 3,
    "successful": 3,
    "failed": 0,
    "generatedAt": "2025-01-17T15:30:45.123Z"
  },
  "details": [
    {
      "email": "user1@example.com",
      "message": "Hello User 1",
      "processed": true,
      "processedAt": "2025-01-17T15:30:44.500Z"
    },
    {
      "email": "user2@example.com",
      "message": "Hello User 2",
      "processed": true,
      "processedAt": "2025-01-17T15:30:44.600Z"
    },
    {
      "email": "user3@example.com",
      "message": "Hello User 3",
      "processed": true,
      "processedAt": "2025-01-17T15:30:44.700Z"
    }
  ]
}
```

## Casos de uso reales

- Procesar listas de emails para envío masivo
- Procesar múltiples archivos en paralelo
- Validar lotes de datos
- Enviar notificaciones después de procesar un lote

## Recursos adicionales

- [Map State](https://docs.aws.amazon.com/step-functions/latest/dg/amazon-states-language-map-state.html)
- [SNS Integration](https://docs.aws.amazon.com/step-functions/latest/dg/connect-sns.html)
