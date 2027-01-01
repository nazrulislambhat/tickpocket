import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import './styles/tokens.css';
import './styles/day.css';
import './styles/legal.css';
import './styles/pages.css';
import { App } from './App.jsx';
import { MotionProvider } from './hooks/useMotion.jsx';

createRoot(document.getElementById('root')).render(
  <StrictMode>
    <MotionProvider>
      <App />
    </MotionProvider>
  </StrictMode>,
);
