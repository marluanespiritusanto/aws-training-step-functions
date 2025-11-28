# Case 2: Parallel State - Obtener Datos de Múltiples Fuentes

## ¿Qué hace este caso?

Obtiene información de 3 APIs diferentes **al mismo tiempo** (en paralelo) y luego agrega todos los resultados en un solo resumen.

**Escenario:** Necesitas datos de múltiples fuentes para crear un dashboard. En lugar de esperar a que termine una llamada antes de hacer la siguiente, las haces todas al mismo tiempo, ahorrando tiempo.

## Conceptos que aprenderás

- **Parallel State**: Ejecutar múltiples tareas simultáneamente
- **ResultPath**: Cómo combinar resultados de ramas paralelas
- **Eficiencia**: Reducir tiempo total ejecutando tareas en paralelo

## Estructura del proyecto

```
case-2/
├── state-machine.json        # Definición del workflow
├── index-fetch-data.js       # Lambda: Obtiene datos de una fuente
├── index-aggregate-results.js # Lambda: Agrega todos los resultados
├── deploy.sh                 # Script para desplegar
├── cleanup.sh                # Script para limpiar
└── package.json              # Dependencias
```

## Cómo ejecutarlo

### 1. Despliega el workflow

```bash
cd case-2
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
  --input '{
    "urls": [
      "https://api1.example.com/data",
      "https://api2.example.com/data",
      "https://api3.example.com/data"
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

### 4. Limpia los recursos

```bash
./cleanup.sh
```

## ¿Cómo funciona por dentro?

### Flujo del workflow

```
Input: {"urls": ["url1", "url2", "url3"]}
    ↓
ObtenerDatosEnParalelo (Parallel)
    ├─ ObtenerDatosAPI1 → resultado1
    ├─ ObtenerDatosAPI2 → resultado2  } Todos al mismo tiempo
    └─ ObtenerDatosAPI3 → resultado3
    ↓
Resultado: [resultado1, resultado2, resultado3]
    ↓
AgregarResultados (Lambda) → Resumen final
```

### Configuración de Parallel

```json
{
  "Type": "Parallel",
  "Branches": [
    {"StartAt": "ObtenerDatosAPI1", "States": {...}},
    {"StartAt": "ObtenerDatosAPI2", "States": {...}},
    {"StartAt": "ObtenerDatosAPI3", "States": {...}}
  ],
  "ResultPath": "$.results"
}
```

**Tiempo de ejecución:**
- **Secuencial**: 3 segundos (1s + 1s + 1s)
- **Paralelo**: 1 segundo (todas al mismo tiempo)

## Ejemplo de outputs

```json
{
  "summary": {
    "totalSources": 3,
    "sources": ["API-1", "API-2", "API-3"],
    "totalRecords": 245,
    "aggregatedAt": "2025-01-17T15:30:45.123Z"
  },
  "details": [
    {
      "source": "API-1",
      "url": "https://api1.example.com/data",
      "data": {"status": "success", "records": 85}
    },
    {
      "source": "API-2",
      "url": "https://api2.example.com/data",
      "data": {"status": "success", "records": 92}
    },
    {
      "source": "API-3",
      "url": "https://api3.example.com/data",
      "data": {"status": "success", "records": 68}
    }
  ]
}
```

## Casos de uso reales

- Obtener datos de múltiples APIs para un dashboard
- Consultar varias bases de datos simultáneamente
- Validar información de múltiples fuentes
- Procesar múltiples archivos en paralelo

## Recursos adicionales

- [Parallel State en Step Functions](https://docs.aws.amazon.com/step-functions/latest/dg/amazon-states-language-parallel-state.html)
- [ResultPath](https://docs.aws.amazon.com/step-functions/latest/dg/input-output-resultpath.html)
