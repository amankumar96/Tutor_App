import { useEffect, useState } from 'react';
import { Redirect } from 'expo-router';
import { ActivityIndicator, View } from 'react-native';
import { useAuth } from '../lib/auth-context';
import { supabase } from '../lib/supabase';

function Loading() {
  return (
    <View style={{ flex: 1, justifyContent: 'center', alignItems: 'center' }}>
      <ActivityIndicator />
    </View>
  );
}

export default function Index() {
  const { authLoading, firebaseUser, profile, profileLoading } = useAuth();
  const [destination, setDestination] = useState<string | null>(null);
  const [checking, setChecking] = useState(false);

  useEffect(() => {
    let active = true;

    async function decide() {
      if (!profile) {
        setDestination(null);
        return;
      }
      setChecking(true);

      if (profile.role === 'parent') {
        const { count } = await supabase
          .from('children')
          .select('id', { count: 'exact', head: true })
          .eq('parent_id', profile.id);
        if (!active) return;
        setDestination(count && count > 0 ? '/(parent)/home' : '/(parent)/register');
      } else if (profile.role === 'teacher') {
        const { data } = await supabase
          .from('teacher_profiles')
          .select('id')
          .eq('id', profile.id)
          .maybeSingle();
        if (!active) return;
        setDestination(data ? '/(teacher)/pending' : '/(teacher)/register');
      } else {
        setDestination('/(parent)/home');
      }

      if (active) setChecking(false);
    }

    decide();
    return () => {
      active = false;
    };
  }, [profile]);

  if (authLoading || profileLoading) return <Loading />;
  if (!firebaseUser) return <Redirect href="/(auth)/login" />;
  if (!profile) return <Redirect href="/(auth)/choose-role" />;
  if (checking || !destination) return <Loading />;

  return <Redirect href={destination as Parameters<typeof Redirect>[0]['href']} />;
}
