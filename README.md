# AWS Training - Step Functions

Taller práctico para aprender a crear workflows serverless usando AWS Step Functions. Aprende los conceptos fundamentales con 5 casos progresivos que puedes completar en 30 minutos.

## 📋 Tabla de Contenido

- [Introducción](#introducción)
- [¿Qué es AWS Step Functions?](#qué-es-aws-step-functions)
- [Prerequisitos](#prerequisitos)
- [Setup inicial](#setup-inicial)
- [Los casos prácticos](#los-casos-prácticos)
  - [Case 1: Retry Pattern](#case-1-retry-pattern)
  - [Case 2: Parallel Processing](#case-2-parallel-processing)
  - [Case 3: Choice + DynamoDB](#case-3-choice--dynamodb)
  - [Case 4: Map + SNS](#case-4-map--sns)
  - [Case 5: Human Approval](#case-5-human-approval)
- [Conceptos clave](#conceptos-clave)
- [Costos estimados](#costos-estimados)
- [Troubleshooting](#troubleshooting)
- [Recursos adicionales](#recursos-adicionales)

## Introducción

Este taller está diseñado para que aprendas AWS Step Functions de forma progresiva. Cada caso enseña un concepto específico y todos juntos forman un conocimiento completo de orquestación serverless.

**Estructura del taller:**
- **6 casos** de complejidad creciente
- **35 minutos** para completar todos
- **Casos sencillos** y fáciles de explicar
- **Documentación completa** en cada caso

## ¿Qué es AWS Step Functions?

AWS Step Functions es un servicio de orquestación serverless que te permite coordinar múltiples servicios de AWS en workflows visuales. En lugar de escribir código complejo para coordinar tareas, defines un diagrama de estado que describe el flujo de trabajo.

**Casos de uso comunes:**
- Orquestar pipelines de ETL
- Coordinar microservicios
- Automatizar flujos de aprobación
- Procesar datos en paralelo
- Manejar retry y errores automáticamente

**Ventajas:**
- Visualización clara del flujo
- Manejo automático de errores y retries
- Escalabilidad automática
- Pago por transición de estado
- Integración nativa con +200 servicios AWS
- Historial completo de ejecuciones

## Prerequisitos

### Software necesario

| Software | Versión mínima | ¿Para qué? | Instalación |
|----------|---------------|------------|-------------|
| **AWS CLI** | 2.x | Interactuar con AWS desde la terminal | [Guía oficial](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) |
| **Node.js** | 18.x o superior | Runtime de Lambda | [nodejs.org](https://nodejs.org/) |
| **jq** | 1.6+ | Procesar JSON en scripts | `brew install jq` (macOS) |
| **Git** | Cualquiera | Control de versiones | [git-scm.com](https://git-scm.com/) |

### Configuración de AWS

```bash
# Configura tu perfil
aws configure --profile refactoring

# O usa el perfil por defecto
aws configure
```

**Permisos necesarios:**
- Step Functions: crear, actualizar, eliminar state machines
- Lambda: crear, actualizar, eliminar funciones
- IAM: crear roles y policies
- DynamoDB: crear, actualizar, eliminar tablas (Case 3, 5)
- SQS: crear, eliminar colas (Case 5)
- SNS: crear, eliminar topics (Case 4)

## Setup inicial

```bash
# Da permisos de ejecución
chmod +x check-prerequisites.sh

# Ejecuta la verificación
./check-prerequisites.sh
```

Este script verifica:
- ✅ Software instalado
- ✅ Conexión con AWS
- ✅ Roles IAM necesarios
- ✅ Permisos de ejecución

## Los casos prácticos

### Case 1: Retry Pattern

**Nivel:** Principiante  
**Duración:** 5 minutos  
**Concepto:** Reintentos automáticos con backoff exponencial  
**Servicios:** Lambda (2 funciones)

Verifica que un servicio esté disponible. Si no está listo, reintenta automáticamente hasta 5 veces con tiempos de espera crecientes.

**Escenario:** Antes de procesar una tarea importante, necesitas asegurarte de que un servicio externo esté disponible.

**Ver más:** [case-1/README.md](case-1/README.md)

### Case 2: Parallel Processing

**Nivel:** Principiante  
**Duración:** 5 minutos  
**Concepto:** Ejecución paralela de tareas independientes  
**Servicios:** Lambda (2 funciones)

Obtiene información de 3 APIs diferentes al mismo tiempo (en paralelo) y luego agrega todos los resultados en un solo resumen.

**Escenario:** Necesitas datos de múltiples fuentes para crear un dashboard. Las obtienes todas al mismo tiempo, ahorrando tiempo.

**Ver más:** [case-2/README.md](case-2/README.md)

### Case 3: Choice + DynamoDB

**Nivel:** Intermedio  
**Duración:** 6 minutos  
**Concepto:** Routing condicional y almacenamiento  
**Servicios:** Lambda (1 función) + DynamoDB

Valida datos de entrada y decide si guardarlos en DynamoDB o rechazarlos según las reglas de validación.

**Escenario:** Un usuario se registra. Necesitas validar que los datos sean correctos y solo guardar si pasan todas las validaciones.

**Ver más:** [case-3/README.md](case-3/README.md)

### Case 4: Map + SNS

**Nivel:** Intermedio  
**Duración:** 7 minutos  
**Concepto:** Procesamiento de arrays y notificaciones  
**Servicios:** Lambda (2 funciones) + SNS

Procesa una lista de emails (cada uno independientemente) y al final envía una notificación SNS con el resumen de todos los procesados.

**Escenario:** Tienes una lista de usuarios a los que necesitas enviar un mensaje. Procesas cada email y al terminar todos, envías una notificación.

**Ver más:** [case-4/README.md](case-4/README.md)

### Case 5: Human Approval

**Nivel:** Avanzado  
**Duración:** 8 minutos  
**Concepto:** Aprobación humana con polling  
**Servicios:** Lambda (1 función) + DynamoDB + SQS

Sistema de aprobación donde una solicitud se guarda en DynamoDB, se envía a una cola SQS para revisión humana, y el workflow espera hasta que un humano apruebe o rechace.

**Escenario:** Un empleado solicita un reembolso. El sistema guarda la solicitud, la envía a una cola para que un manager la revise, y espera hasta que el manager apruebe o rechace.

**Ver más:** [case-5/README.md](case-5/README.md)

### Case 6: API Gateway Integration

**Nivel:** Avanzado  
**Duración:** 7 minutos  
**Concepto:** Invocar Step Functions desde HTTP  
**Servicios:** Lambda (2 funciones) + SNS + API Gateway

Mismo flujo que el Case 4, pero ahora puedes invocar el workflow a través de un endpoint HTTP de API Gateway en lugar de usar AWS CLI.

**Escenario:** Tienes una aplicación web que necesita procesar emails. Simplemente haces un POST HTTP al endpoint y el workflow se ejecuta automáticamente.

**Ver más:** [case-6/README.md](case-6/README.md)

---

## Conceptos clave

### Tipos de estados

| Tipo | Descripción | Caso de ejemplo |
|------|-------------|-----------------|
| **Task** | Ejecuta una acción (Lambda, etc.) | Todos los casos |
| **Retry** | Reintenta automáticamente | Case 1 |
| **Parallel** | Ejecuta ramas simultáneamente | Case 2 |
| **Map** | Procesa cada item de un array | Case 4 |
| **Choice** | Toma decisiones basadas en condiciones | Case 3, 5 |
| **Wait** | Espera un tiempo determinado | Case 5 |
| **Pass** | Pasa datos sin procesar | Case 5 |
| **Fail** | Termina con error | Todos |

### Retry Pattern

```json
{
  "Retry": [{
    "ErrorEquals": ["States.TaskFailed"],
    "IntervalSeconds": 2,
    "MaxAttempts": 5,
    "BackoffRate": 2.0
  }]
}
```

- `IntervalSeconds`: Tiempo de espera inicial
- `MaxAttempts`: Número máximo de reintentos
- `BackoffRate`: Multiplicador del tiempo de espera

### Parallel State

```json
{
  "Type": "Parallel",
  "Branches": [
    {"StartAt": "Task1", "States": {...}},
    {"StartAt": "Task2", "States": {...}}
  ]
}
```

- Todas las ramas se ejecutan simultáneamente
- El output es un array con resultados de cada rama
- Accede con `$[0]`, `$[1]`, etc.

### Choice State

```json
{
  "Type": "Choice",
  "Choices": [{
    "Variable": "$.isValid",
    "BooleanEquals": true,
    "Next": "Approve"
  }],
  "Default": "Reject"
}
```

- Evalúa condiciones en orden
- Primera condición que se cumple determina el siguiente estado
- Siempre incluye un `Default`

### Map State

```json
{
  "Type": "Map",
  "ItemsPath": "$.items",
  "MaxConcurrency": 3,
  "Iterator": {
    "StartAt": "ProcessItem",
    "States": {...}
  }
}
```

- Procesa cada elemento de un array
- `MaxConcurrency` limita procesamiento paralelo
- El output es un array con resultados de cada iteración

### Integraciones directas

Step Functions puede invocar servicios AWS directamente sin Lambda:

- **DynamoDB**: `arn:aws:states:::dynamodb:putItem`, `getItem`, `updateItem`
- **SQS**: `arn:aws:states:::sqs:sendMessage`
- **SNS**: `arn:aws:states:::sns:publish`

## Costos estimados

Para completar todos los casos (30 minutos):

| Servicio | Uso estimado | Costo aprox. |
|----------|--------------|--------------|
| **Step Functions** | ~50 ejecuciones, 300 transiciones | $0.00 (capa gratuita) |
| **Lambda** | ~150 invocaciones, 10GB-seg | $0.00 (capa gratuita) |
| **DynamoDB** | ~100 operaciones | $0.00 (capa gratuita) |
| **SQS** | ~10 mensajes | $0.00 (capa gratuita) |
| **SNS** | ~10 notificaciones | $0.00 (capa gratuita) |
| **TOTAL** | - | **$0.00** |

**Capa gratuita de AWS:**
- Step Functions: 4,000 transiciones/mes (Standard)
- Lambda: 1M requests/mes + 400,000 GB-seg
- DynamoDB: 25GB almacenamiento + 200M requests/mes
- SQS: 1M requests/mes
- SNS: 1M requests/mes

Si limpias los recursos después de cada caso, no deberías generar costos.

## Troubleshooting

### Error: "Permission denied"
```bash
chmod +x check-prerequisites.sh
chmod +x case-*/deploy.sh
chmod +x case-*/cleanup.sh
```

### Error: "An error occurred (ExpiredToken)"
```bash
aws sts get-caller-identity
# Si falla, reconfigura:
aws configure --profile refactoring
```

### Error: "StateMachineDoesNotExist"
```bash
aws stepfunctions list-state-machines --region us-east-1
```

### Error: "ExecutionFailed"
Revisa los logs de CloudWatch:
```bash
aws logs tail /aws/lambda/<function-name> --follow --region us-east-1
```

## Recursos adicionales

### Documentación oficial
- [AWS Step Functions Developer Guide](https://docs.aws.amazon.com/step-functions/latest/dg/welcome.html)
- [Amazon States Language (ASL)](https://docs.aws.amazon.com/step-functions/latest/dg/concepts-amazon-states-language.html)
- [Best Practices](https://docs.aws.amazon.com/step-functions/latest/dg/best-practices.html)

### Herramientas útiles
- [Step Functions Workflow Studio](https://aws.amazon.com/step-functions/workflow-studio/) - Editor visual
- [AWS SAM](https://aws.amazon.com/serverless/sam/) - Framework oficial
- [Serverless Framework](https://www.serverless.com/) - Framework para apps serverless

### Próximos pasos

Después de completar este taller, puedes explorar:
1. **Express Workflows** - Para workflows de alta frecuencia
2. **Nested Workflows** - State machines que invocan otras
3. **Task Tokens** - Patrones avanzados de aprobación humana
4. **X-Ray Tracing** - Debugging distribuido avanzado
5. **EventBridge Integration** - Disparar workflows desde eventos

---

**¿Preguntas? ¿Encontraste un bug?** Abre un issue en el repositorio.

**¡Buen aprendizaje!** 🚀
