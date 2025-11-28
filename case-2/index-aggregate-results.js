export async function handler(event) {
  const { results } = event;

  console.log(`Aggregating ${results.length} results`);

  const totalRecords = results.reduce(
    (sum, result) => sum + (result.data?.records || 0),
    0
  );

  const sources = results.map((r) => r.source);

  return {
    summary: {
      totalSources: results.length,
      sources,
      totalRecords,
      aggregatedAt: new Date().toISOString(),
    },
    details: results,
  };
}
