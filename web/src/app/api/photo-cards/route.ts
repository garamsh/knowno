import { streamPhoto } from "@/features/decks";

/**
 * One photo read into cards, streamed as each part of the page is read: not a Server Action, since
 * its answer is a stream, which stack-nextjs §3 gives a Route Handler, and several are read at once.
 */
export function POST(request: Request) {
  return streamPhoto(request);
}
