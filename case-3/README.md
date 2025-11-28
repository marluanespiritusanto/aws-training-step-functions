# Case 3: Choice State + DynamoDB - Validar y Guardar Datos

## ¿Qué hace este caso?

Valida datos de entrada (usuario, email, edad) y decide si guardarlos en DynamoDB o rechazarlos según las reglas de validación.

**Escenario:** Un usuario se registra en tu sistema. Necesitas validar que los datos sean correctos (email válido, edad entre 18-120) y solo guardar en la base de datos si pasan todas las validaciones.

## Conceptos que aprenderás

- **Choice State**: Tomar decisiones basadas en condiciones
- **DynamoDB Integration**: Guardar datos directamente desde Step Functions
- **Conditional Logic**: Routing basado en resultados de validación

## Estructura del proyecto

```
case-3/
├── state-machine.json      # Definición del workflow
├── index-validate-data.js  # Lambda: Valida los datos
├── deploy.sh               # Script para desplegar
├── cleanup.sh              # Script para limpiar
└── package.json            # Dependencias
```

## Cómo ejecutarlo

### 1. Despliega el workflow

```bash
cd case-3
./deploy.sh
```

Este script crea:
- 1 tabla DynamoDB (usuarios)
- 1 función Lambda (validación)
- 1 State Machine
- Todos los permisos IAM necesarios

### 2. Ejecuta el workflow

**Caso 1: Datos válidos (se guardan en DynamoDB)**
```bash
aws stepfunctions start-execution \
  --state-machine-arn <ARN_DE_TU_STATE_MACHINE> \
  --profile refactoring \
  --region us-east-1 \
  --input '{"userId": "user-123", "email": "user@example.com", "age": 25}'
```

**Caso 2: Datos inválidos (se rechazan)**
```bash
aws stepfunctions start-execution \
  --state-machine-arn <ARN_DE_TU_STATE_MACHINE> \
  --profile refactoring \
  --region us-east-1 \
  --input '{"userId": "user-456", "email": "user@example.com", "age": 15}'
```

### 3. Verifica los resultados

**Ver usuario guardado en DynamoDB:**
```bash
aws dynamodb get-item \
  --table-name aws-training-stepfunctions-case-3-users \
  --key '{"userId": {"S": "user-123"}}' \
  --profile refactoring \
  --region us-east-1 | jq
```

### 4. Limpia los recursos

```bash
./cleanup.sh
```

## ¿Cómo funciona por dentro?

### Flujo del workflow

```
Input: {"userId": "user-123", "email": "user@example.com", "age": 25}
    ↓
ValidarDatos (Lambda)
    ├─ isValid = true → GuardarEnDynamoDB (DynamoDB directo) → Fin ✅
    └─ isValid = false → RechazarDatos (Pass) → Fin ❌
```

### Estado Choice

```json
{
  "Type": "Choice",
  "Choices": [
    {
      "Variable": "$.isValid",
      "BooleanEquals": true,
      "Next": "GuardarEnDynamoDB"
    }
  ],
  "Default": "RechazarDatos"
}
```

### Integración directa con DynamoDB

```json
{
  "Type": "Task",
  "Resource": "arn:aws:states:::dynamodb:putItem",
  "Parameters": {
    "TableName": "${UsersTable}",
    "Item": {
      "userId": {"S.$": "$.userId"},
      "email": {"S.$": "$.email"},
      "age": {"N.$": "States.Format('{}', $.age)"}
    }
  }
}
```

## Ejemplo de outputs

**Datos válidos (guardados):**
```json
{
  "userId": "user-123",
  "email": "user@example.com",
  "age": 25,
  "status": "ACTIVE",
  "createdAt": "2025-01-17T15:30:45.123Z"
}
```

**Datos inválidos (rechazados):**
```json
{
  "status": "REJECTED",
  "reason": "Age must be between 18 and 120",
  "message": "Data validation failed"
}
```

## Casos de uso reales

- Validación y registro de usuarios
- Procesamiento condicional de datos
- Filtrado de datos antes de guardar
- Aprobación/rechazo basado en reglas

## Recursos adicionales

- [Choice State](https://docs.aws.amazon.com/step-functions/latest/dg/amazon-states-language-choice-state.html)
- [DynamoDB Integration](https://docs.aws.amazon.com/step-functions/latest/dg/connect-ddb.html)
