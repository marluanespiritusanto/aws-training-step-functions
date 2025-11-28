export async function handler(event) {
  const { userId, email, age } = event;

  console.log(`Validating data for user: ${userId}`);

  if (!userId || typeof userId !== "string") {
    throw new Error("userId is required and must be a string");
  }

  if (!email || !email.includes("@")) {
    throw new Error("Valid email is required");
  }

  if (!age || age < 18 || age > 120) {
    return {
      ...event,
      isValid: false,
      reason: "Age must be between 18 and 120",
      validatedAt: new Date().toISOString(),
    };
  }

  return {
    ...event,
    isValid: true,
    validatedAt: new Date().toISOString(),
  };
}
