/**
 * Whether the browser can show the picture at [url], told from its first bytes: a format it has no
 * decoder for, as HEIC in most, cannot be.
 */
export function canShow(url: string): Promise<boolean> {
  return new Promise((resolve) => {
    const image = new Image();
    image.onload = () => {
      resolve(true);
    };
    image.onerror = () => {
      resolve(false);
    };
    image.src = url;
  });
}
