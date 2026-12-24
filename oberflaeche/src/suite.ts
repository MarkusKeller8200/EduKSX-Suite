import { useEffect, useState } from 'react';

/** /module.json, geschrieben von «eduksx»: Version der Suite und eingeschaltete Module. */
export type Suite = {
    version: string;
    stufe: string;
    datenschutz: string;
    rechtliches: string;
    module: { schluessel: string; name: string; untertitel: string }[];
};

/** Jedes Modul hat eine eigene Adresse unter der Adresse der Suite. */
export const adresse = (schluessel: string) => `${location.protocol}//${schluessel}.${location.host}/`;

export async function holen<T>(pfad: string): Promise<T> {
    const antwort = await fetch(pfad, { cache: 'no-store' });
    if (!antwort.ok) throw new Error(`${pfad}: ${antwort.status}`);
    return antwort.json();
}

/** Beim Laden und danach regelmässig ausführen, solange die Seite sichtbar ist. */
export function useWiederholt(aufgabe: () => void, sekunden: number) {
    useEffect(() => {
        aufgabe();
        const uhr = setInterval(() => document.hidden || aufgabe(), sekunden * 1000);
        return () => clearInterval(uhr);
    }, []);
}

/** Angaben zur Suite; `null` solange sie laden, `undefined` wenn sie sich nicht laden lassen. */
export function useSuite(): Suite | null | undefined {
    const [suite, setSuite] = useState<Suite | null | undefined>(null);
    useEffect(() => {
        holen<Suite>('/module.json').then(setSuite, () => setSuite(undefined));
    }, []);
    return suite;
}
