import { Suspense } from "react";
import { createClient } from "@/lib/supabase/server";
import { redirect } from "next/navigation";
import { AppSidebar, type SidebarTenantCase } from "@/components/app-sidebar";
import {
  SidebarInset,
  SidebarProvider,
  SidebarTrigger,
} from "@/components/ui/sidebar";
import { format } from "date-fns";
import {
  forwardingNoticeAnswer,
  sidebarDeadlineBadge,
  tenantDeadlineDisplay,
} from "@/lib/letters/deadline";
import s from "./dashboard.module.css";


// Fetches profile + case data and renders the fully-populated sidebar.
// Wrapped in Suspense so the layout shell renders before this completes.
async function SidebarData({ userId, email }: { userId: string; email: string }) {
  const supabase = await createClient();
  const [{ data: profile }, { data: tenantCase }] = await Promise.all([
    supabase.from("profiles").select("is_admin").eq("id", userId).single(),
    supabase
      .from("cases")
      .select("id, status, move_out_date, statutory_deadline, amount_withheld_cents, contingency_pct")
      .eq("tenant_id", userId)
      .order("created_at", { ascending: false })
      .limit(1)
      .maybeSingle(),
  ]);

  // The deadline line uses the same date as the case page and the letters
  // (the tenant's forwarding-notice answer), not the stored move-out + 21.
  let sidebarCase: SidebarTenantCase | null = null;
  if (tenantCase) {
    const { data: messages } = await supabase
      .from("case_messages")
      .select("message_type, dispatch_metadata, created_at")
      .eq("case_id", tenantCase.id)
      .eq("is_admin_only", false)
      .eq("message_type", "system");
    const { move_out_date, statutory_deadline, ...rest } = tenantCase;
    sidebarCase = {
      ...rest,
      deadline_badge:
        move_out_date && statutory_deadline
          ? sidebarDeadlineBadge(
              tenantDeadlineDisplay(
                { move_out_date, statutory_deadline },
                forwardingNoticeAnswer(messages ?? [])
              ),
              format(new Date(), "yyyy-MM-dd")
            )
          : null,
    };
  }

  return (
    <AppSidebar
      email={email}
      isAdmin={profile?.is_admin ?? false}
      tenantCase={sidebarCase}
    />
  );
}

function SidebarFallback({ email }: { email: string }) {
  return (
    <AppSidebar
      email={email}
      isAdmin={false}
      tenantCase={null}
      loading={true}
    />
  );
}

export default async function DashboardLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  // Only block on auth — shell renders as soon as this resolves
  const supabase = await createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();

  if (!user) {
    redirect("/login");
  }

  return (
    <SidebarProvider>
      <Suspense fallback={<SidebarFallback email={user.email ?? ""} />}>
        <SidebarData userId={user.id} email={user.email ?? ""} />
      </Suspense>
      <SidebarInset>
        <header className={s.header}>
          <div className={s.headerLeft}>
            <SidebarTrigger className="-ml-1" />
            <div className={s.vSep} />
            <span className={s.headerLabel}>Dashboard</span>
          </div>
          <span className={s.headerRight}><b>§</b> 47a-21</span>
        </header>
        <div className="flex-1 overflow-auto">
          <div className={`max-w-2xl mx-auto px-4 sm:px-6 py-8 ${s.page}`}>{children}</div>
        </div>
      </SidebarInset>
    </SidebarProvider>
  );
}
