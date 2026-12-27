import { forwardRefinement } from "@/features/decks";

/** Cards just made, refined and streamed back, as the photo's cards are (stack-nextjs §3). */
export function POST(request: Request) {
  return forwardRefinement(request);
}
