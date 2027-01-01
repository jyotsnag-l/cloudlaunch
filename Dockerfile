FROM python:3.12-slim
WORKDIR /srv
COPY app ./app
# Run as a normal user, not the administrator
USER nobody
EXPOSE 8000
CMD ["python", "-m", "app.missing"]
