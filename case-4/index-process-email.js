export async function handler(event) {
  const { email, message } = event;

  console.log(`Processing email for: ${email}`);

  // Simular procesamiento (validar email, formatear mensaje, etc.)
  await new Promise((resolve) => setTimeout(resolve, 500));

  return {
    email,
    message,
    processed: true,
    processedAt: new Date().toISOString(),
  };
}

