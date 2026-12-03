importScripts(
  'https://www.gstatic.com/firebasejs/13.3.0/firebase-app-compat.js',
  'https://www.gstatic.com/firebasejs/13.3.0/firebase-messaging-compat.js',
);

firebase.initializeApp({
  apiKey: 'AIzaSyBkFft8mPch2QBPc0WtmLFqe2ieS9yaDdg',
  appId: '1:961497472310:web:a86727cbf30896cde9a797',
  messagingSenderId: '961497472310',
  projectId: 'bookingapp-ff02b',
});

firebase.messaging();
