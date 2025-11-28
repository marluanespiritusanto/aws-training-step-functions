let attempt = 0;

export async function handler(event) {
  attempt++;
  const { serviceName } = event;

  console.log(`Checking service ${serviceName} - Attempt ${attempt}`);

  // Simular que el servicio falla las primeras 2 veces
  if (attempt < 3) {
    throw new Error(`Service ${serviceName} is not ready yet (attempt ${attempt})`);
  }

  // Reset para la próxima ejecución
  attempt = 0;

  return {
    serviceName,
    status: "ready",
    message: `Service ${serviceName} is now available`,
    checkedAt: new Date().toISOString(),
  };
}

