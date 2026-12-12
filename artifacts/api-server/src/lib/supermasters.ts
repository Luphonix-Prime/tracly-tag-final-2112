import { eq, and, notInArray } from "drizzle-orm";
import { usersTable } from "@workspace/db";

export const SUPERMASTER_ALLOWED_EMAILS = [
  "dhyey2112004@gmail.com",
  "parthpd006@gmail.com",
  "keval.j.patel9978@gmail.com",
] as const;

export const SUPERMASTER_OTP_RECIPIENT =
  process.env.SUPERMASTER_OTP_EMAIL || "ariontra.team@gmail.com";

export const UNSET_PASSWORD_SENTINEL = "__PASSWORD_NOT_SET__";

export function isAllowedSupermasterEmail(email?: string | null): boolean {
  if (!email) return false;
  return SUPERMASTER_ALLOWED_EMAILS.includes(
    email.trim().toLowerCase() as (typeof SUPERMASTER_ALLOWED_EMAILS)[number]
  );
}

/**
 * Ensures ONLY the 3 authorized emails hold the super_master role, removes any
 * legacy/unauthorized super_master accounts (e.g. supermaster@tracelytag.com),
 * and creates missing authorized accounts without a fixed password so each
 * owner sets their own password via Forgot Password.
 */
export async function ensureSupermasterAccounts(dbInstance: any): Promise<void> {
  // Remove any legacy or unauthorized super_master accounts
  await dbInstance
    .delete(usersTable)
    .where(
      and(
        eq(usersTable.role, "super_master"),
        notInArray(usersTable.email, [...SUPERMASTER_ALLOWED_EMAILS])
      )
    );

  // Ensure each of the 3 allowed emails exists as super_master
  for (const email of SUPERMASTER_ALLOWED_EMAILS) {
    const [existing] = await dbInstance
      .select()
      .from(usersTable)
      .where(eq(usersTable.email, email))
      .limit(1);

    if (!existing) {
      await dbInstance.insert(usersTable).values({
        username: email,
        email,
        phone: null,
        passwordHash: UNSET_PASSWORD_SENTINEL,
        role: "super_master",
        companyId: null,
        isActive: true,
      });
    } else if (existing.role !== "super_master" || existing.companyId !== null || !existing.isActive) {
      await dbInstance
        .update(usersTable)
        .set({
          role: "super_master",
          companyId: null,
          isActive: true,
        })
        .where(eq(usersTable.id, existing.id));
    }
  }
}
