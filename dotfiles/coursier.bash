if command -v cs >/dev/null 2>&1; then
  export JAVA_HOME=$(cs java-home)
fi
