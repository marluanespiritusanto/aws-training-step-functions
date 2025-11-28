export async function handler(event) {
  const { source, url } = event;

  console.log(`Fetching data from ${source}: ${url}`);

  // Simular llamada a API externa
  // En producción, aquí harías: await fetch(url)
  await new Promise((resolve) => setTimeout(resolve, 1000));

  // Simular respuesta
  const data = {
    source,
    url,
    timestamp: new Date().toISOString(),
    data: {
      status: "success",
      records: Math.floor(Math.random() * 100) + 1,
    },
  };

  return data;
}

