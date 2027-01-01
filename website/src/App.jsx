import { useEffect } from 'react';
import { BrowserRouter, Navigate, Route, Routes, useLocation } from 'react-router-dom';
import { BuildingPage } from './pages/BuildingPage.jsx';
import { HomePage } from './pages/HomePage.jsx';
import { IdeasPage } from './pages/IdeasPage.jsx';
import { LegalPage } from './pages/LegalPage.jsx';

function ScrollManager() {
  const { pathname, hash, key } = useLocation();
  useEffect(() => {
    if (hash) {
      const target = document.getElementById(hash.slice(1));
      if (target) {
        target.scrollIntoView();
        return;
      }
    }
    window.scrollTo(0, 0);
  }, [pathname, hash, key]);
  return null;
}

export function App() {
  return (
    <BrowserRouter>
      <ScrollManager />
      <Routes>
        <Route path="/" element={<HomePage />} />
        <Route path="/building" element={<BuildingPage />} />
        <Route path="/ideas" element={<IdeasPage />} />
        <Route path="/privacy" element={<LegalPage slug="privacy" />} />
        <Route path="/terms" element={<LegalPage slug="terms" />} />
        <Route path="/support" element={<LegalPage slug="support" />} />
        <Route path="/delete-account" element={<Navigate to="/privacy#rights" replace />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </BrowserRouter>
  );
}
