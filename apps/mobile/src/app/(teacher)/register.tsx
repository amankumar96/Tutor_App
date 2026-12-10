import { useState } from 'react';
import {
  View,
  Text,
  TextInput,
  Button,
  StyleSheet,
  Alert,
  ScrollView,
  ActivityIndicator,
} from 'react-native';
import { router } from 'expo-router';
import * as DocumentPicker from 'expo-document-picker';
import { useAuth } from '../../lib/auth-context';
import { supabase } from '../../lib/supabase';
import { DOC_TYPES, type DocType } from '../../types/db';
import { uniqueFileSuffix } from '../../lib/ids';

export default function TeacherRegister() {
  const { firebaseUser, profile } = useAuth();
  const [fullName, setFullName] = useState(profile?.full_name ?? '');
  const [phone, setPhone] = useState('');
  const [bio, setBio] = useState('');
  const [yearsExperience, setYearsExperience] = useState('');
  const [subjects, setSubjects] = useState('');
  const [gradeLevels, setGradeLevels] = useState('');
  const [uploaded, setUploaded] = useState<Record<DocType, string | null>>({
    degree: null,
    certificate: null,
    id_proof: null,
    experience_letter: null,
  });
  const [saving, setSaving] = useState(false);

  async function pickAndUpload(docType: DocType) {
    if (!firebaseUser) return;
    const result = await DocumentPicker.getDocumentAsync({ type: ['application/pdf', 'image/*'] });
    if (result.canceled || !result.assets?.length) return;
    const asset = result.assets[0];

    const response = await fetch(asset.uri);
    const blob = await response.blob();
    const extension = asset.name?.split('.').pop() ?? 'dat';
    const path = `${firebaseUser.uid}/${docType}-${uniqueFileSuffix()}.${extension}`;

    const { error: uploadError } = await supabase.storage
      .from('teacher-documents')
      .upload(path, blob, { contentType: asset.mimeType ?? 'application/octet-stream' });

    if (uploadError) {
      Alert.alert('Upload failed', uploadError.message);
      return;
    }

    setUploaded((prev) => ({ ...prev, [docType]: path }));
  }

  async function submit() {
    if (!firebaseUser) return;
    if (!fullName.trim()) {
      Alert.alert('Missing info', 'Please add your name.');
      return;
    }
    const missingDocs = DOC_TYPES.filter((d) => !uploaded[d.type]);
    if (missingDocs.length > 0) {
      Alert.alert('Missing documents', `Please upload: ${missingDocs.map((d) => d.label).join(', ')}`);
      return;
    }

    setSaving(true);

    const { error: profileError } = await supabase
      .from('profiles')
      .update({ full_name: fullName.trim(), phone: phone.trim() })
      .eq('id', firebaseUser.uid);

    if (profileError) {
      setSaving(false);
      Alert.alert('Could not save profile', profileError.message);
      return;
    }

    const { error: teacherError } = await supabase.from('teacher_profiles').upsert({
      id: firebaseUser.uid,
      bio: bio.trim(),
      years_experience: yearsExperience ? Number(yearsExperience) : null,
      subjects: subjects.split(',').map((s) => s.trim()).filter(Boolean),
      grade_levels: gradeLevels.split(',').map((s) => s.trim()).filter(Boolean),
    });

    if (teacherError) {
      setSaving(false);
      Alert.alert('Could not save teacher profile', teacherError.message);
      return;
    }

    const docRows = DOC_TYPES.map((d) => ({
      teacher_id: firebaseUser.uid,
      doc_type: d.type,
      file_path: uploaded[d.type]!,
    }));

    const { error: docsError } = await supabase.from('teacher_documents').insert(docRows);

    setSaving(false);

    if (docsError) {
      Alert.alert('Could not save documents', docsError.message);
      return;
    }

    router.replace('/');
  }

  if (saving) {
    return (
      <View style={styles.center}>
        <ActivityIndicator />
      </View>
    );
  }

  return (
    <ScrollView contentContainerStyle={styles.container}>
      <Text style={styles.heading}>Your profile</Text>
      <TextInput style={styles.input} placeholder="Full name" value={fullName} onChangeText={setFullName} />
      <TextInput
        style={styles.input}
        placeholder="Phone number"
        value={phone}
        onChangeText={setPhone}
        keyboardType="phone-pad"
      />
      <TextInput
        style={[styles.input, styles.multiline]}
        placeholder="Tell us about your teaching experience"
        value={bio}
        onChangeText={setBio}
        multiline
      />
      <TextInput
        style={styles.input}
        placeholder="Years of experience"
        value={yearsExperience}
        onChangeText={setYearsExperience}
        keyboardType="number-pad"
      />
      <TextInput
        style={styles.input}
        placeholder="Subjects (comma separated, e.g. Maths, Science)"
        value={subjects}
        onChangeText={setSubjects}
      />
      <TextInput
        style={styles.input}
        placeholder="Grade levels (comma separated, e.g. Grade 1-5)"
        value={gradeLevels}
        onChangeText={setGradeLevels}
      />

      <Text style={styles.heading}>Upload documents</Text>
      {DOC_TYPES.map((d) => (
        <View key={d.type} style={styles.docRow}>
          <Text style={styles.docLabel}>
            {d.label} {uploaded[d.type] ? '✅' : ''}
          </Text>
          <Button title={uploaded[d.type] ? 'Replace' : 'Upload'} onPress={() => pickAndUpload(d.type)} />
        </View>
      ))}

      <View style={{ height: 16 }} />
      <Button title="Submit for verification" onPress={submit} />
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  container: { padding: 24, gap: 12 },
  center: { flex: 1, justifyContent: 'center', alignItems: 'center' },
  heading: { fontSize: 18, fontWeight: '600', marginTop: 16, marginBottom: 4 },
  input: {
    borderWidth: 1,
    borderColor: '#ccc',
    borderRadius: 8,
    paddingHorizontal: 12,
    paddingVertical: 10,
    fontSize: 16,
  },
  multiline: { minHeight: 80, textAlignVertical: 'top' },
  docRow: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    paddingVertical: 8,
    borderBottomWidth: 1,
    borderBottomColor: '#eee',
  },
  docLabel: { fontSize: 15, flex: 1, marginRight: 8 },
});
