export async function handler(event) {
  const { requestId, requesterName, amount, reason } = event;

  console.log(`Creating approval request: ${requestId}`);

  if (!requestId || !requesterName || !amount || !reason) {
    throw new Error("requestId, requesterName, amount, and reason are required");
  }

  if (amount <= 0) {
    throw new Error("Amount must be positive");
  }

  return {
    requestId,
    requesterName,
    amount,
    reason,
    status: "PENDING_APPROVAL",
    createdAt: new Date().toISOString(),
  };
}

