import { useState } from 'react';
import { View, Text, Button, StyleSheet, Alert, ActivityIndicator } from 'react-native';
import { router } from 'expo-router';
import { useAuth } from '../../lib/auth-context';
import { supabase } from '../../lib/supabase';
import type { Role } from '../../types/db';

export default function ChooseRole() {
  const { firebaseUser, refreshProfile } = useAuth();
  const [saving, setSaving] = useState(false);

  async function chooseRole(role: Role) {
    if (!firebaseUser) return;
    setSaving(true);
    const { error } = await supabase.from('profiles').upsert({
      id: firebaseUser.uid,
      role,
      full_name: firebaseUser.displayName,
      email: firebaseUser.email,
      avatar_url: firebaseUser.photoURL,
    });
    setSaving(false);
    if (error) {
      Alert.alert('Could not save your role', error.message);
      return;
    }
    await refreshProfile();
    router.replace('/');
  }

  if (saving) {
    return (
      <View style={styles.container}>
        <ActivityIndicator />
      </View>
    );
  }

  return (
    <View style={styles.container}>
      <Text style={styles.title}>Who are you signing up as?</Text>
      <Button title="I'm a Parent / Guardian" onPress={() => chooseRole('parent')} />
      <View style={{ height: 16 }} />
      <Button title="I'm a Teacher" onPress={() => chooseRole('teacher')} />
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, justifyContent: 'center', alignItems: 'center', padding: 24 },
  title: { fontSize: 22, fontWeight: '600', marginBottom: 24, textAlign: 'center' },
});
