# Urban website

The Urban website, written in React and built with Vite.

## Run it

Start the backend on port 8088 first, then:

```powershell
npm install
npm run dev
```

The website opens at `http://localhost:5173`. The dev server sends `/api` and `/uploads` to the backend.

| Command | What it does |
|---|---|
| `npm run dev` | Starts the website for development |
| `npm run build` | Builds the final files in `dist/` |
| `npm run lint` | Checks the code |

To run the whole project with Docker, see the main `README.md`. Every request the website can send is described in `docs/FRONTEND_API_CONTRACT.pdf`.
