"use client";

import { useEffect } from "react";

import { forgetForms } from "../section-form";

/** Forgets the forms this browser remembers for the notes of the account that left. Draws nothing. */
export function ForgetForms() {
  useEffect(forgetForms, []);
  return null;
}
