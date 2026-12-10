import { useCallback, useEffect, useState } from 'react';
import { View, Text, TextInput, Button, StyleSheet, FlatList, Alert } from 'react-native';
import { useAuth } from '../../lib/auth-context';
import { supabase } from '../../lib/supabase';
import type { Child } from '../../types/db';

export default function ParentHome() {
  const { firebaseUser, profile, signOutUser } = useAuth();
  const [children, setChildren] = useState<Child[]>([]);
  const [showAddChild, setShowAddChild] = useState(false);
  const [childName, setChildName] = useState('');
  const [childAge, setChildAge] = useState('');
  const [gradeLevel, setGradeLevel] = useState('');
  const [saving, setSaving] = useState(false);

  const loadChildren = useCallback(async () => {
    if (!firebaseUser) return;
    const { data } = await supabase.from('children').select('*').eq('parent_id', firebaseUser.uid);
    setChildren((data as Child[]) ?? []);
  }, [firebaseUser]);

  useEffect(() => {
    void (async () => {
      await loadChildren();
    })();
  }, [loadChildren]);

  async function addChild() {
    if (!firebaseUser || !childName.trim()) return;
    setSaving(true);
    const { error } = await supabase.from('children').insert({
      parent_id: firebaseUser.uid,
      name: childName.trim(),
      age: childAge ? Number(childAge) : null,
      grade_level: gradeLevel.trim() || null,
    });
    setSaving(false);
    if (error) {
      Alert.alert('Could not add child', error.message);
      return;
    }
    setChildName('');
    setChildAge('');
    setGradeLevel('');
    setShowAddChild(false);
    loadChildren();
  }

  return (
    <View style={styles.container}>
      <Text style={styles.welcome}>Welcome, {profile?.full_name ?? 'there'} 👋</Text>
      <Text style={styles.subheading}>Your children</Text>

      <FlatList
        data={children}
        keyExtractor={(item) => item.id}
        renderItem={({ item }) => (
          <View style={styles.childRow}>
            <Text style={styles.childName}>{item.name}</Text>
            <Text style={styles.childMeta}>
              {[item.age ? `${item.age} yrs` : null, item.grade_level].filter(Boolean).join(' · ')}
            </Text>
          </View>
        )}
        ListEmptyComponent={<Text style={styles.empty}>No children added yet.</Text>}
      />

      {showAddChild ? (
        <View style={styles.addForm}>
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
            placeholder="Grade level"
            value={gradeLevel}
            onChangeText={setGradeLevel}
          />
          <Button title={saving ? 'Saving...' : 'Save child'} onPress={addChild} disabled={saving} />
        </View>
      ) : (
        <Button title="Add another child" onPress={() => setShowAddChild(true)} />
      )}

      <View style={{ height: 24 }} />
      <Text style={styles.comingSoon}>Tutor search is coming soon.</Text>
      <Button title="Sign out" color="#999" onPress={signOutUser} />
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, padding: 24, gap: 12 },
  welcome: { fontSize: 22, fontWeight: '700' },
  subheading: { fontSize: 16, fontWeight: '600', marginTop: 12 },
  childRow: { paddingVertical: 8, borderBottomWidth: 1, borderBottomColor: '#eee' },
  childName: { fontSize: 16, fontWeight: '600' },
  childMeta: { fontSize: 13, color: '#777' },
  empty: { color: '#999', paddingVertical: 8 },
  addForm: { gap: 8, marginTop: 8 },
  input: {
    borderWidth: 1,
    borderColor: '#ccc',
    borderRadius: 8,
    paddingHorizontal: 12,
    paddingVertical: 10,
    fontSize: 16,
  },
  comingSoon: { color: '#999', textAlign: 'center' },
});
