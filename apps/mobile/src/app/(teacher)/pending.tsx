import { View, Text, Button, StyleSheet } from 'react-native';
import { useAuth } from '../../lib/auth-context';

export default function TeacherPending() {
  const { profile, signOutUser } = useAuth();

  return (
    <View style={styles.container}>
      <Text style={styles.emoji}>⏳</Text>
      <Text style={styles.title}>Thanks, {profile?.full_name ?? 'there'}!</Text>
      <Text style={styles.body}>
        We&apos;re reviewing your profile and documents. Our team will call you shortly to schedule a
        short interview before your account goes live.
      </Text>
      <View style={{ height: 24 }} />
      <Button title="Sign out" color="#999" onPress={signOutUser} />
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, justifyContent: 'center', alignItems: 'center', padding: 32 },
  emoji: { fontSize: 48, marginBottom: 16 },
  title: { fontSize: 20, fontWeight: '700', marginBottom: 12, textAlign: 'center' },
  body: { fontSize: 15, color: '#555', textAlign: 'center', lineHeight: 22 },
});
