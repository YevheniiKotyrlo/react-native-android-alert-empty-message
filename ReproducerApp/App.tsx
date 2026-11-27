/**
 * @format
 */

import { useEffect } from 'react';
import { Alert, StyleSheet, Text, View } from 'react-native';

function App() {
  useEffect(() => {
    Alert.alert('Discard changes?', undefined, [
      { text: 'Keep editing', style: 'cancel' },
      { text: 'Discard', style: 'destructive' },
    ]);
  }, []);

  return (
    <View style={styles.container}>
      <Text>Alert.alert('Discard changes?', undefined, buttons)</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    alignItems: 'center',
    flex: 1,
    justifyContent: 'center',
  },
});

export default App;
