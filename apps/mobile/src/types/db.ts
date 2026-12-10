export type Role = 'parent' | 'teacher' | 'admin';

export type Profile = {
  id: string;
  role: Role;
  full_name: string | null;
  email: string | null;
  phone: string | null;
  address_text: string | null;
  avatar_url: string | null;
};

export type Child = {
  id: string;
  parent_id: string;
  name: string;
  age: number | null;
  grade_level: string | null;
  notes: string | null;
};

export type VerificationStatus =
  | 'pending_docs'
  | 'interview_scheduled'
  | 'interview_done'
  | 'approved'
  | 'rejected';

export type TeacherProfile = {
  id: string;
  bio: string | null;
  years_experience: number | null;
  subjects: string[];
  grade_levels: string[];
  hourly_rate: number | null;
  verification_status: VerificationStatus;
};

export type DocType = 'degree' | 'certificate' | 'id_proof' | 'experience_letter';

export type TeacherDocument = {
  id: string;
  teacher_id: string;
  doc_type: DocType;
  file_path: string;
  status: 'pending' | 'approved' | 'rejected';
};

export const DOC_TYPES: { type: DocType; label: string }[] = [
  { type: 'degree', label: 'Degree certificate' },
  { type: 'certificate', label: 'Teaching certificate' },
  { type: 'id_proof', label: 'Government ID proof' },
  { type: 'experience_letter', label: 'Experience letter' },
];
