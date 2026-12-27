import { parseUserId } from "./action-call";
import {
  parsePlanFilter,
  parseStatusFilter,
  parseUserSort,
  type UserListAddress,
  userPageSizes,
} from "./user-list";

/** The page of the users' list an address names, from 1; the first when it names none or no whole number. */
function pageNumber(value: string | string[] | undefined): number {
  return typeof value === "string" && /^[1-9]\d{0,4}$/.test(value) ? Number(value) : 1;
}

/** The users' list's address as [params] name it, each part its default where it names none it knows. */
export function userListAddress(
  params: Record<string, string | string[] | undefined>,
): UserListAddress {
  const size = userPageSizes.find((known) => String(known) === params.size) ?? userPageSizes[0];
  return {
    plan: parsePlanFilter(params.plan),
    status: parseStatusFilter(params.status),
    sort: parseUserSort(params.sort),
    tests: params.tests === "1",
    page: pageNumber(params.page),
    size,
    user: typeof params.user === "string" ? parseUserId(params.user) : null,
  };
}
