export async function handler(event) {
  const { processedEmails } = event;

  console.log(`Generating summary for ${processedEmails.length} emails`);

  const successCount = processedEmails.filter((e) => e.processed).length;
  const failedCount = processedEmails.length - successCount;

  return {
    summary: {
      total: processedEmails.length,
      successful: successCount,
      failed: failedCount,
      generatedAt: new Date().toISOString(),
    },
    details: processedEmails,
  };
}

