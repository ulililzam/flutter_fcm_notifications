# Example

Shows the whole setup: [lib/main.dart](lib/main.dart).

## Run it

1. Create a project in the [Firebase Console](https://console.firebase.google.com) and register the apps with id `com.example.flutter_fcm_notifications_example` (Android) and your Xcode bundle id (iOS).
2. Add the config files:
   - `android/app/google-services.json`
   - `ios/Runner/GoogleService-Info.plist` (add it through Xcode)
3. iOS only: select your signing team, add the **Push Notifications** capability and upload an APNs key to Firebase.
4. `flutter run`

## Send a test message

Copy the FCM token from the app, then in Firebase Console → Cloud Messaging, create a notification and choose **Send test message**.

To test a data-only message, use the Admin SDK:

```javascript
await admin.messaging().send({
  token: 'DEVICE_FCM_TOKEN',
  data: { title: 'Data message', body: 'Shown by the package' },
  android: { priority: 'high' },
  apns: { payload: { aps: { contentAvailable: true } } },
});
```
