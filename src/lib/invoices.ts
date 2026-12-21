import { addDays, format } from "date-fns";
import { PAYMENT_DUE_DAYS } from "@/lib/constants";

/**
 * Fee invoice math for a reported recovery. Pure; the server actions write.
 *
 * The database enforces the same numbers for tenant-session inserts
 * (supabase/migrations/20261221_invoices_tenant_insert_guard.sql): the amount
 * must equal round(recovered × contingency_pct / 100) and the due date must be
 * today + PAYMENT_DUE_DAYS (± 1 day). Change one, change the other.
 */

/** Tribune's fee on a recovered amount, in integer cents, rounded half-up. */
export function recoveryFeeCents(recoveredCents: number, contingencyPct: number): number {
  return Math.round((recoveredCents * contingencyPct) / 100);
}

/** The invoice due date for a recovery reported at `now`, as yyyy-MM-dd. */
export function invoiceDueDate(now: Date = new Date()): { date: Date; iso: string } {
  const date = addDays(now, PAYMENT_DUE_DAYS);
  return { date, iso: format(date, "yyyy-MM-dd") };
}

/** Shown to the tenant when the case resolved but the invoice didn't save. */
export const INVOICE_DELAYED_MESSAGE =
  "Recovery reported. Case marked as resolved. Tribune will send your fee invoice separately.";

/** Shown to the tenant when the case resolved and the invoice saved. */
export const RECOVERY_REPORTED_MESSAGE = "Recovery reported. Case marked as resolved.";

/**
 * What reportRecovery() tells the tenant once the case is resolved. The case
 * stays resolved either way; a missing invoice is surfaced to Tribune through
 * the admin exception queue (`invoice_missing`), not hidden.
 */
export function recoveryReportMessage(invoiceCreated: boolean): string {
  return invoiceCreated ? RECOVERY_REPORTED_MESSAGE : INVOICE_DELAYED_MESSAGE;
}
