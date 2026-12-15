// Auto-generated types from Supabase
import { Database } from './supabase';
import { REVIEW_SLA } from '@/lib/constants';

// Type aliases for convenience (maps generated types to old interface names)
export type CaseStatus = Database['public']['Enums']['case_status'];
export type MessageType = Database['public']['Enums']['message_type'];
export type ActionType = Database['public']['Enums']['action_type'];

export type Profile = Database['public']['Tables']['profiles']['Row'];
export type Case = Database['public']['Tables']['cases']['Row'];
export type CaseMessage = Database['public']['Tables']['case_messages']['Row'];
export type CaseAction = Database['public']['Tables']['case_actions']['Row'];

// Helper constants (not auto-generated)
export const STATUS_LABELS: Record<CaseStatus, string> = {
  intake_submitted: "Intake Submitted",
  under_review: "Under Review",
  correspondence_ready: "Ready to Send",
  letter_sent: "Letter Sent",
  awaiting_landlord: "Awaiting Response",
  landlord_responded: "Landlord Responded",
  resolved: "Resolved",
  closed: "Closed",
  declined: "Declined",
  // In the enum since 20260414_first_slice.sql; no code sets these yet.
  awaiting_tenant: "Awaiting Your Reply",
  in_collections: "Fee Overdue",
  dead: "Closed",
};

export const STATUS_DESCRIPTIONS: Record<CaseStatus, string> = {
  intake_submitted: `Tribune has received your case and will review it ${REVIEW_SLA}. Your demand letter is sent only after you approve it.`,
  under_review: "Tribune is reviewing your case details. Your demand letter is sent only after you approve it.",
  correspondence_ready: "Tribune is preparing to send a letter to your landlord.",
  letter_sent: "Tribune has sent correspondence to your landlord.",
  awaiting_landlord: "Tribune has sent a letter. Waiting for your landlord to respond.",
  landlord_responded: "Your landlord has responded. Tribune is preparing the next step.",
  resolved: "Your case has been resolved.",
  closed: "This case has been closed.",
  declined: "Tribune is unable to take this case.",
  // In the enum since 20260414_first_slice.sql; no code sets these yet.
  awaiting_tenant: "Tribune needs information from you to continue.",
  in_collections: "Tribune's fee invoice for this case is overdue.",
  dead: "This case has been closed.",
};
