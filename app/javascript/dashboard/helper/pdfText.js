// Text of a PDF read in the browser (the server has no PDF reader); pdf.js is loaded only when used
export const readPdfText = async file => {
  const pdfjs = await import('pdfjs-dist');
  const worker = await import('pdfjs-dist/build/pdf.worker.min.mjs?url');
  pdfjs.GlobalWorkerOptions.workerSrc = worker.default;
  const pdf = await pdfjs.getDocument({ data: await file.arrayBuffer() })
    .promise;
  const pages = [];
  for (let number = 1; number <= pdf.numPages; number += 1) {
    // eslint-disable-next-line no-await-in-loop
    const page = await pdf.getPage(number);
    // eslint-disable-next-line no-await-in-loop
    const { items } = await page.getTextContent();
    pages.push(items.map(item => item.str).join(' '));
  }
  return pages.join('\n\n').trim();
};
