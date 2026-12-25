export function resolveFile(root: string, url: string): string | null;
export function parseRange(
  header: string | null,
  size: number,
): { start: number; end: number } | null;
export function serveFile(root: string, request: Request): Promise<Response>;
