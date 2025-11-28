export async function handler(event) {
  const { serviceName, status, message } = event;

  console.log(`Notification: ${message}`);

  return {
    notification: `✅ ${message}`,
    serviceName,
    status,
    notifiedAt: new Date().toISOString(),
  };
}
