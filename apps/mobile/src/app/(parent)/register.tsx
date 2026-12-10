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
import { useAuth } from '../../lib/auth-context';
import { supabase } from '../../lib/supabase';

export default function ParentRegister() {
  const { firebaseUser, profile } = useAuth();
  const [fullName, setFullName] = useState(profile?.full_name ?? '');
  const [phone, setPhone] = useState('');
  const [addressText, setAddressText] = useState('');
  const [childName, setChildName] = useState('');
  const [childAge, setChildAge] = useState('');
  const [gradeLevel, setGradeLevel] = useState('');
  const [saving, setSaving] = useState(false);

  async function submit() {
    if (!firebaseUser) return;
    if (!fullName.trim() || !childName.trim()) {
      Alert.alert('Missing info', 'Please add your name and at least one child.');
      return;
    }

    setSaving(true);

    const { error: profileError } = await supabase
      .from('profiles')
      .update({ full_name: fullName.trim(), phone: phone.trim(), address_text: addressText.trim() })
      .eq('id', firebaseUser.uid);

    if (profileError) {
      setSaving(false);
      Alert.alert('Could not save profile', profileError.message);
      return;
    }

    const { error: childError } = await supabase.from('children').insert({
      parent_id: firebaseUser.uid,
      name: childName.trim(),
      age: childAge ? Number(childAge) : null,
      grade_level: gradeLevel.trim() || null,
    });

    setSaving(false);

    if (childError) {
      Alert.alert('Could not save child', childError.message);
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
      <Text style={styles.heading}>Tell us about you</Text>
      <TextInput
        style={styles.input}
        placeholder="Your full name"
        value={fullName}
        onChangeText={setFullName}
      />
      <TextInput
        style={styles.input}
        placeholder="Phone number"
        value={phone}
        onChangeText={setPhone}
        keyboardType="phone-pad"
      />
      <TextInput
        style={styles.input}
        placeholder="Address"
        value={addressText}
        onChangeText={setAddressText}
      />

      <Text style={styles.heading}>Add your child</Text>
      <TextInput
        style={styles.input}
        placeholder="Child's name"
        value={childName}
        onChangeText={setChildName}
      />
      <TextInput
        style={styles.input}
        placeholder="Age"
        value={childAge}
        onChangeText={setChildAge}
        keyboardType="number-pad"
      />
      <TextInput
        style={styles.input}
        placeholder="Grade level (e.g. Grade 5)"
        value={gradeLevel}
        onChangeText={setGradeLevel}
      />

      <Button title="Finish registration" onPress={submit} />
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
});
