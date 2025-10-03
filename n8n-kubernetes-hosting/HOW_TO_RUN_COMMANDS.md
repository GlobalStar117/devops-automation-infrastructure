# How to Execute Shell Commands in N8n v1.105.3

## Important Note
The **Execute Command** node has been deprecated in newer versions of N8n for security reasons. Here are the modern alternatives:

## Method 1: Using the Code Node (Recommended)

The Code node can execute shell commands using Node.js's child_process module:

### Example 1: Simple Command
```javascript
const { execSync } = require('child_process');

// Execute a simple command
const result = execSync('echo "Hello from N8n"', { encoding: 'utf-8' });

return [{
  json: {
    output: result
  }
}];
```

### Example 2: Multiple Commands
```javascript
const { execSync } = require('child_process');

// Execute multiple commands
const commands = [
  'date',
  'pwd',
  'ls -la',
  'echo $HOME'
];

const results = {};
for (const cmd of commands) {
  try {
    results[cmd] = execSync(cmd, { encoding: 'utf-8' }).trim();
  } catch (error) {
    results[cmd] = `Error: ${error.message}`;
  }
}

return [{
  json: results
}];
```

### Example 3: With Error Handling
```javascript
const { execSync } = require('child_process');

try {
  // Your command here
  const output = execSync('your-command-here', { 
    encoding: 'utf-8',
    timeout: 30000 // 30 seconds timeout
  });
  
  return [{
    json: {
      success: true,
      output: output
    }
  }];
} catch (error) {
  return [{
    json: {
      success: false,
      error: error.message,
      stderr: error.stderr ? error.stderr.toString() : null
    }
  }];
}
```

## Method 2: Using SSH Node

If you need to execute commands on a remote server, use the SSH node:
1. Add an SSH node to your workflow
2. Configure SSH credentials
3. Use "Execute Command" operation
4. Enter your shell commands

## Method 3: Using HTTP Request to External Service

For complex operations, you can:
1. Create a simple API endpoint that executes commands
2. Use the HTTP Request node to call that endpoint
3. Return the results

## Method 4: Using Docker/Kubernetes Jobs

For production environments, consider:
1. Creating Kubernetes Jobs for command execution
2. Using the Kubernetes node in N8n to trigger these jobs
3. Monitoring job completion and retrieving results

## Security Considerations

1. **Never execute untrusted input** - Always validate and sanitize any user input
2. **Use environment variables** for sensitive data
3. **Limit command scope** - Only allow specific, predefined commands
4. **Monitor execution** - Log all command executions for audit purposes

## Available Shell in N8n Container

The N8n container uses Alpine Linux with:
- `/bin/sh` (busybox shell) - Available by default
- `/bin/bash` - NOT available by default
- Node.js - Available for JavaScript execution

## Example Workflow

1. **Trigger**: Webhook or Schedule Trigger
2. **Code Node**: Execute shell command
3. **IF Node**: Check if command succeeded
4. **Success Path**: Process results
5. **Error Path**: Send notification

## Troubleshooting

If commands aren't working:
1. Check the N8n logs: `kubectl logs -n n8n deployment/n8n`
2. Verify environment variables are set correctly
3. Test with simple commands first (`echo`, `date`)
4. Check file permissions if accessing files
5. Ensure the command exists in the container

## Access N8n

Your N8n instance: http://ab3f17735561442219ba84406a355963-251673653.us-east-2.elb.amazonaws.com:5678 