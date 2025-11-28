# Case 1: Retry Pattern - Health Check

## ¿Qué hace este caso?

Verifica que un servicio esté disponible. Si el servicio no está listo, reintenta automáticamente hasta 5 veces con tiempos de espera crecientes (backoff exponencial).

**Escenario:** Antes de procesar una tarea importante, necesitas asegurarte de que un servicio externo esté disponible. El sistema verifica el estado y si falla, espera un poco más cada vez antes de intentar de nuevo.

## Conceptos que aprenderás

- **Retry Pattern**: Reintentos automáticos cuando algo falla
- **Backoff Exponencial**: El tiempo de espera aumenta con cada intento (2s, 4s, 8s, 16s...)
- **Error Handling**: Manejo básico de errores con Catch

## Estructura del proyecto

```
case-1/
├── state-machine.json      # Definición del workflow
├── index-check-service.js  # Lambda: Verifica si el servicio está listo
├── index-notify-ready.js   # Lambda: Notifica que el servicio está listo
├── deploy.sh               # Script para desplegar
├── cleanup.sh              # Script para limpiar
└── package.json            # Dependencias (ninguna en este caso)
```

## Cómo ejecutarlo

### 1. Despliega el workflow

```bash
cd case-1
./deploy.sh
```

Este script crea:
- 2 funciones Lambda
- 1 State Machine
- Todos los permisos IAM necesarios

### 2. Ejecuta el workflow

```bash
aws stepfunctions start-execution \
  --state-machine-arn <ARN_DE_TU_STATE_MACHINE> \
  --profile refactoring \
  --region us-east-1 \
  --input '{"serviceName": "payment-api"}'
```

**Nota:** El servicio simula fallos las primeras 2 veces, así que verás los reintentos en acción.

### 3. Verifica el resultado

```bash
# Obtén el ARN de ejecución del output anterior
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
Input: {"serviceName": "payment-api"}
    ↓
VerificarServicio (Lambda)
    ├─ Éxito → NotificarListo (Lambda) → Fin ✅
    └─ Falla → Retry (espera 2s) → Intenta de nuevo
        └─ Falla → Retry (espera 4s) → Intenta de nuevo
            └─ ... hasta 5 intentos
                └─ Si todos fallan → ErrorHandler ❌
```

### Configuración de Retry

```json
{
  "Retry": [{
    "ErrorEquals": ["States.TaskFailed"],
    "IntervalSeconds": 2,      // Espera inicial: 2 segundos
    "MaxAttempts": 5,          // Máximo 5 intentos
    "BackoffRate": 2.0         // Multiplica el tiempo por 2 cada vez
  }]
}
```

**Tiempos de espera:**
- Intento 1: 2 segundos
- Intento 2: 4 segundos (2 × 2)
- Intento 3: 8 segundos (4 × 2)
- Intento 4: 16 segundos (8 × 2)
- Intento 5: 32 segundos (16 × 2)

## Ejemplo de outputs

**Éxito (después de algunos reintentos):**
```json
{
  "notification": "✅ Service payment-api is now available",
  "serviceName": "payment-api",
  "status": "ready",
  "notifiedAt": "2025-01-17T15:30:45.123Z"
}
```

**Fallo (después de 5 intentos):**
```json
{
  "error": {
    "Error": "ServiceUnavailable",
    "Cause": "Service failed to become ready after multiple attempts"
  }
}
```

## Casos de uso reales

- Verificar que un servicio esté disponible antes de procesar
- Health checks de APIs externas
- Esperar a que un recurso esté listo
- Manejo de fallos transitorios en servicios

## Recursos adicionales

- [Retry Pattern en Step Functions](https://docs.aws.amazon.com/step-functions/latest/dg/concepts-error-handling.html#error-handling-retrying-after-an-error)
- [Backoff Exponencial](https://en.wikipedia.org/wiki/Exponential_backoff)
