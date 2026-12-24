import { Alert, EduksxIcon, type EduksxIconName, Spinner, Tile, TileGrid } from '@eduksx/ui';
import { TriangleAlert } from '@eduksx/ui/lucide';
import { StrictMode, useState } from 'react';
import { createRoot } from 'react-dom/client';
import './app.css';
import { Rahmen } from './rahmen';
import { adresse, type Suite, useSuite, useWiederholt } from './suite';

function Modul({ schluessel, name, untertitel }: Suite['module'][number]) {
    const [laeuft, setLaeuft] = useState(true);
    useWiederholt(() => {
        fetch(`/zustand/${schluessel}`, { cache: 'no-store' }).then((a) => setLaeuft(a.ok), () => setLaeuft(false));
    }, 30);
    return (
        <Tile title={name} href={adresse(schluessel)} icon={<EduksxIcon name={schluessel as EduksxIconName} size={32} />}>
            {untertitel}
            {!laeuft && (
                <span className="mt-2 flex items-center gap-1 text-warning">
                    <TriangleAlert className="size-4" aria-hidden /> Zurzeit nicht erreichbar
                </span>
            )}
        </Tile>
    );
}

function Start() {
    const suite = useSuite();
    return (
        <Rahmen suite={suite} titel="Anwendungen" text="Alle Anwendungen dieser Installation.">
            {suite === null && <Spinner showLabel label="Anwendungen werden geladen" />}
            {suite === undefined && (
                <Alert variant="destructive" title="Anwendungen nicht geladen">Bitte die Seite neu laden.</Alert>
            )}
            {suite && (
                <>
                    <h2 className="sr-only">Module</h2>
                    <TileGrid label="Anwendungen">{suite.module.map((m) => <Modul key={m.schluessel} {...m} />)}</TileGrid>
                </>
            )}
        </Rahmen>
    );
}

createRoot(document.getElementById('seite')!).render(<StrictMode><Start /></StrictMode>);
