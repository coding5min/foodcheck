"use client";

import { useEffect, useState } from "react";

// Client error boundary: it cannot read the cookie on the server, so it reads
// document.cookie for the language.
export default function ErrorPage({ error, reset }: { error: Error & { digest?: string }; reset: () => void }) {
  const [ru, setRu] = useState(false);
  useEffect(() => {
    setRu(document.cookie.split("; ").includes("lang=ru"));
    console.error(error);
  }, [error]);
  return (
    <section className="panel center" role="alert">
      <div className="big-emoji" aria-hidden="true">🔌</div>
      <h1>{ru ? "Не удалось загрузить данные" : "Деректерді жүктеу мүмкін болмады"}</h1>
      <p>{ru ? "Сервер временно недоступен. Попробуй ещё раз через несколько секунд." : "Сервер уақытша қолжетімсіз. Бірнеше секундтан кейін қайталап көр."}</p>
      <button type="button" className="btn btn-primary" onClick={reset}>
        {ru ? "Повторить" : "Қайталау"}
      </button>
    </section>
  );
}
