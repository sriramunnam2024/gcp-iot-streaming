# Flex Template image for sensor_streaming (optional packaging path).
# Primary demo launch: scripts/launch_streaming.ps1 (DataflowRunner).
ARG IMAGE_PYTHON_VERSION=3.10
ARG BEAM_VERSION=2.75.0

FROM gcr.io/dataflow-templates-base/python3-template-launcher-base:latest AS launcher

FROM apache/beam_python${IMAGE_PYTHON_VERSION}_sdk:${BEAM_VERSION}

COPY --from=launcher /opt/google/dataflow/python_template_launcher /opt/google/dataflow/python_template_launcher

WORKDIR /template

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY sensor_streaming.py .

ENV FLEX_TEMPLATE_PYTHON_PY_FILE=/template/sensor_streaming.py
