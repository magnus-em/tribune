import { readFileSync } from 'fs';
import { join } from 'path';
import { PAYMENT_DUE_DAYS } from '../constants';
import {
  INVOICE_DELAYED_MESSAGE,
  RECOVERY_REPORTED_MESSAGE,
  invoiceDueDate,
  recoveryFeeCents,
  recoveryReportMessage,
} from '../invoices';

const MIGRATION = readFileSync(
  join(__dirname, '../../../supabase/migrations/20261221_invoices_tenant_insert_guard.sql'),
  'utf8'
);

describe('recoveryFeeCents', () => {
  test('15% of $300.00 is $45.00', () => {
    expect(recoveryFeeCents(30000, 15)).toBe(4500);
  });

  test('rounds half-up to whole cents', () => {
    expect(recoveryFeeCents(10, 15)).toBe(2); // 1.5 → 2
    expect(recoveryFeeCents(30, 15)).toBe(5); // 4.5 → 5
    expect(recoveryFeeCents(3, 15)).toBe(0); // 0.45 → 0
  });

  test('always an integer number of cents', () => {
    for (let cents = 1; cents <= 5000; cents += 7) {
      for (const pct of [10, 15, 25]) {
        expect(Number.isInteger(recoveryFeeCents(cents, pct))).toBe(true);
      }
    }
  });

  // Same formula as the database guard, which rounds a numeric half away from
  // zero: for whole-percent rates, k/100 is a .5 only when exactly representable.
  test('matches exact half-up rounding for whole-percent rates', () => {
    for (let cents = 1; cents <= 20000; cents += 13) {
      for (const pct of [10, 15, 25]) {
        const k = cents * pct;
        const exact = Math.floor(k / 100) + (k % 100 >= 50 ? 1 : 0);
        expect(recoveryFeeCents(cents, pct)).toBe(exact);
      }
    }
  });
});

describe('invoiceDueDate', () => {
  test('is PAYMENT_DUE_DAYS after the report, as yyyy-MM-dd', () => {
    expect(PAYMENT_DUE_DAYS).toBe(7);
    expect(invoiceDueDate(new Date(2026, 11, 21, 12)).iso).toBe('2026-12-28');
    expect(invoiceDueDate(new Date(2026, 11, 28, 12)).iso).toBe('2027-01-04');
  });
});

describe('the database guard agrees with the app', () => {
  test('due-day constant matches PAYMENT_DUE_DAYS', () => {
    const m = MIGRATION.match(/due_days constant integer := (\d+);/);
    expect(m).not.toBeNull();
    expect(Number(m![1])).toBe(PAYMENT_DUE_DAYS);
  });

  test('fee formula is round(recovered × contingency_pct / 100)', () => {
    expect(MIGRATION).toContain(
      'expected_fee := round(recovered::numeric * coalesce(c.contingency_pct, 15) / 100)::integer;'
    );
  });
});

describe('recoveryReportMessage', () => {
  test('with an invoice', () => {
    expect(recoveryReportMessage(true)).toBe(RECOVERY_REPORTED_MESSAGE);
  });

  test('without an invoice, says Tribune sends it separately', () => {
    expect(recoveryReportMessage(false)).toBe(INVOICE_DELAYED_MESSAGE);
    expect(INVOICE_DELAYED_MESSAGE).toMatch(/Tribune will send your fee invoice separately/);
  });

  test('Tribune is the actor: no "we", "I", "the team", or "admin"', () => {
    for (const msg of [INVOICE_DELAYED_MESSAGE, RECOVERY_REPORTED_MESSAGE]) {
      expect(msg).not.toMatch(/\b(we|I|us|our|team|admin)\b/i);
    }
  });
});
